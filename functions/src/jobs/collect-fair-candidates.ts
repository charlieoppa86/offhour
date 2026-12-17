import { FieldValue, getFirestore, type Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { onSchedule } from "firebase-functions/scheduler";
import { FAIR_VENUE_CODES, type FairVenue } from "../../../shared/fair-venues";
import { startRun } from "../lib/job-run";
import { spaced } from "./collect-exhibitions";
import { fairCategory } from "../../../shared/candidate-categories";
import {
  COEX_TYPES,
  coexListUrl,
  kintexListUrl,
  parseCoexDetail,
  parseCoexList,
  parseKintexDetail,
  parseKintexList,
  parseSetecDetail,
  parseSetecList,
  setecListUrl,
  type FairDetail,
  type FairListing,
} from "./fair-sources";
import { seoulToday } from "./seoul-events";

/**
 * FN-05 박람회 후보 수집 (2026-12-16, api.md 5-1, db.md 2-15). 매주 월요일 07:30 (서울).
 *
 * 코엑스·세텍·킨텍스 공식 홈페이지 일정에서 오늘~180일 안의 행사를 읽어 fairCandidates/{전시장}_{번호}에 저장합니다.
 * 분류(B2C·B2B·세미나/학회·교육·취/창업·기타)는 제목·분류 단어로 첫 판단(audience, shared/candidate-categories.ts)만 하고,
 * 운영자가 관리자 웹(ADM-11)에서 고치거나 골라 등록합니다.
 *
 * - 새 후보만 상세 페이지를 읽음 (관람 시간·입장료·주최·홈페이지). 상세를 못 읽었으면 다음 실행에서 다시
 * - 아직 처리 안 한 후보(status new)는 목록 값(행사명·기간·장소·포스터)을 최신으로 갱신
 * - 운영자가 처리한 후보(registered·rejected·duplicate)는 건드리지 않음
 * - 끝난 new 후보는 expired로
 * - 전시장 하나가 실패해도 나머지는 계속. 요청 사이 1초 간격
 */

export const LOOKAHEAD_DAYS = 180;
const MAX_PAGES = 15;
export const FETCH_GAP_MS = 1000;
const TIMEOUT_MS = 20_000;
const MAX_HTML_CHARS = 3_000_000;
const UA = "Mozilla/5.0 (compatible; OffhourBot/1.0)";

export type FetchText = (url: string) => Promise<string>;

export function addDays(iso: string, days: number): string {
  const d = new Date(`${iso}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

export const fairId = (l: Pick<FairListing, "venue" | "sourceId">) => `${l.venue}_${l.sourceId}`;

/**
 * 같은 행사인지 보는 열쇠: 전시장 + 시작일 + 행사명(띄어쓰기·기호·대소문자 무시).
 * 전시장이 같은 행사를 다른 번호로 다시 올려도, 운영자가 삭제한 행사면 새 후보로 만들지 않기 위해 씀
 */
export const fairKey = (l: Pick<FairListing, "venue" | "startDate" | "title">) =>
  `${l.venue}|${l.startDate}|${l.title.toLowerCase().replace(/[^\p{L}\p{N}]/gu, "")}`;

/** 목록 페이지를 새 항목이 안 나올 때까지 넘깁니다 (마지막 다음 쪽이 빈 쪽이거나 같은 쪽을 다시 줘도 멈춤) */
async function readPages(
  fetchText: FetchText,
  urlOf: (page: number) => string,
  parse: (html: string) => FairListing[],
): Promise<FairListing[]> {
  const seen = new Map<string, FairListing>();
  for (let page = 1; page <= MAX_PAGES; page++) {
    const fresh = parse(await fetchText(urlOf(page))).filter((l) => !seen.has(l.sourceId));
    if (fresh.length === 0) break;
    for (const l of fresh) seen.set(l.sourceId, l);
  }
  return [...seen.values()];
}

/** 한 전시장의 오늘~180일 행사 (끝난 것·너무 먼 것 제외) */
export async function listVenue(venue: FairVenue, fetchText: FetchText, today: string): Promise<FairListing[]> {
  const to = addDays(today, LOOKAHEAD_DAYS);
  let all: FairListing[] = [];
  if (venue === "coex") {
    for (const type of COEX_TYPES) all.push(...(await readPages(fetchText, (p) => coexListUrl(type, p, today, to), parseCoexList)));
  } else if (venue === "setec") {
    all = await readPages(fetchText, setecListUrl, parseSetecList);
  } else {
    all = await readPages(fetchText, (p) => kintexListUrl(p, today, to), parseKintexList);
  }
  const byId = new Map(all.map((l) => [l.sourceId, l]));
  return [...byId.values()].filter((l) => l.endDate >= today && l.startDate <= to);
}

const DETAIL_PARSERS: Record<FairVenue, (html: string) => FairDetail> = {
  coex: parseCoexDetail,
  setec: parseSetecDetail,
  kintex: parseKintexDetail,
};

/** Firestore는 undefined 값을 받지 않으므로 뺍니다 */
function defined<T extends object>(o: T): Partial<T> {
  return Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined)) as Partial<T>;
}

/** 저장할 후보 문서 (status·firstSeenAt 제외) */
export function candidateFields(l: FairListing, detail: FairDetail | undefined) {
  const { audience, hints } = fairCategory(l.title, l.kind);
  const d = detail ? defined(detail) : undefined;
  return defined({
    venue: l.venue,
    sourceId: l.sourceId,
    url: l.url,
    title: l.title,
    startDate: l.startDate,
    endDate: l.endDate,
    hall: l.hall,
    kind: l.kind,
    imageUrl: l.imageUrl,
    // 상세를 못 읽었으면 필드를 두지 않아 다음 실행에서 다시 읽음
    detail: d,
    audience,
    hints,
  });
}

type VenueResult = { listed: number; created: number; updated: number; decided: number; detailFailed: number; error?: string };

export async function collectFairCandidatesOnce(opts: { db?: Firestore; fetchText: FetchText; today?: string }) {
  const db = opts.db ?? getFirestore();
  const today = opts.today ?? seoulToday();
  const now = FieldValue.serverTimestamp();
  const venues = {} as Record<FairVenue, VenueResult>;

  // 운영자가 삭제한 후보 (번호가 바뀌어 다시 올라온 같은 행사도 건너뜀)
  const deletedSnap = await db.collection("fairCandidates").where("status", "==", "deleted").get();
  const deletedKeys = new Set(
    deletedSnap.docs.map((d) => fairKey({ venue: d.get("venue"), startDate: d.get("startDate") ?? "", title: d.get("title") ?? "" })),
  );

  for (const venue of FAIR_VENUE_CODES) {
    const r: VenueResult = { listed: 0, created: 0, updated: 0, decided: 0, detailFailed: 0 };
    venues[venue] = r;
    let listings: FairListing[];
    try {
      listings = await listVenue(venue, opts.fetchText, today);
    } catch (err) {
      r.error = String(err);
      logger.warn("박람회 일정을 읽지 못함", { venue, err: r.error });
      continue;
    }
    r.listed = listings.length;
    if (listings.length === 0) continue;

    const refs = listings.map((l) => db.doc(`fairCandidates/${fairId(l)}`));
    const snaps = await db.getAll(...refs);
    const writer = db.bulkWriter();
    for (const [i, l] of listings.entries()) {
      const snap = snaps[i];
      if (snap.exists && snap.get("status") !== "new") {
        r.decided++;
        continue;
      }
      if (!snap.exists && deletedKeys.has(fairKey(l))) {
        r.decided++;
        continue;
      }
      let detail: FairDetail | undefined = snap.exists ? snap.get("detail") : undefined;
      if (!detail) {
        try {
          detail = DETAIL_PARSERS[venue](await opts.fetchText(l.url));
        } catch (err) {
          r.detailFailed++;
          logger.warn("박람회 상세를 읽지 못함", { venue, url: l.url, err: String(err) });
        }
      }
      const fields = { ...candidateFields(l, detail), status: "new", lastSeenAt: now };
      if (snap.exists) {
        // 목록 값이 바뀌었을 수 있어 통째로 다시 씀. new 후보에서 운영자가 쓴 값은 손으로 고친 분류뿐 → 그것만 지킴
        const manual = snap.get("audienceManual") === true ? { audience: snap.get("audience"), audienceManual: true } : {};
        writer.set(refs[i], { ...fields, ...manual, firstSeenAt: snap.get("firstSeenAt") ?? now });
        r.updated++;
      } else {
        writer.create(refs[i], { ...fields, firstSeenAt: now });
        r.created++;
      }
    }
    await writer.close();
  }

  // 처리하지 않은 채 끝난 후보 (색인 없이: status 하나로 읽고 날짜는 여기서 거름, 수백 건 이하)
  const open = await db.collection("fairCandidates").where("status", "==", "new").get();
  const ended = open.docs.filter((d) => (d.get("endDate") ?? "") < today);
  const writer = db.bulkWriter();
  for (const d of ended) writer.update(d.ref, { status: "expired", reviewedAt: now });
  await writer.close();

  return { today, venues, expired: ended.length };
}

/** 전시장 홈페이지 읽기: 요청 사이 간격을 두고, 실패·너무 큰 응답은 오류 */
export function venueFetch(gapMs = FETCH_GAP_MS): FetchText {
  return spaced(async (url: string) => {
    const res = await fetch(url, {
      headers: { "User-Agent": UA, Accept: "text/html" },
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${url}`);
    const text = await res.text();
    if (text.length > MAX_HTML_CHARS) throw new Error(`응답이 너무 커요: ${url}`);
    return text;
  }, gapMs);
}

export const collectFairCandidates = onSchedule(
  {
    // 매주 월·목 오전 7시 30분 (2026-12-18부터 주 2회, 팝업 수집 뒤)
    schedule: "30 7 * * 1,4",
    timeZone: "Asia/Seoul",
    retryCount: 1,
    timeoutSeconds: 540,
    memory: "256MiB",
  },
  async (event) => {
    const run = await startRun("collectFairCandidates", event.scheduleTime);
    if (!run) {
      logger.info("이미 처리했거나 처리 중인 실행이라 건너뜀", { scheduleTime: event.scheduleTime });
      return;
    }
    try {
      const result = await collectFairCandidatesOnce({ fetchText: venueFetch() });
      logger.info("박람회 후보 수집 완료", result);
      await run.update({ finishedAt: FieldValue.serverTimestamp(), result });
    } catch (err) {
      logger.error("박람회 후보 수집 실패", { err: String(err) });
      await run.update({ finishedAt: FieldValue.serverTimestamp(), error: String(err) });
      throw err;
    }
  },
);
