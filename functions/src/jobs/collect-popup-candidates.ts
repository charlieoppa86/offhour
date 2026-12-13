import { createHash } from "node:crypto";
import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { defineSecret } from "firebase-functions/params";
import { onSchedule } from "firebase-functions/scheduler";
import regionsJson from "../../../shared/regions.json";
import { searchNaver, type NaverKeys, type NaverKind, type SearchHit } from "../lib/naver";
import { titleKey } from "./dedupe";
import { seoulToday } from "./seoul-events";

/**
 * FN-02 팝업 후보 수집 (api.md 5-1, blueprint "팝업 수집 절차"). 매주 월요일 07:00 (서울).
 *
 * 11개 지역 × "팝업"·"팝업스토어" = 검색어 22개 → 네이버 블로그·뉴스(EXT-03) 최신순
 * → 최근 14일 글 중 제목에 "팝업"과 그 지역 이름(별칭 포함)이 있고, 끝난 팝업(성료·종료) 기사가 아닌 것만
 *   (2026-12-14 실제 측정: 이 조건 없이 2주 1,471건 → 지역 이름 조건으로 842건)
 * → popupCandidates/{URL 해시}에 status "new"로 저장.
 * 제목·링크·게시일만 저장합니다 (본문·사진·작성자 X). 운영자가 관리자 웹(ADM-03)에서 확인해 행사로 등록합니다.
 *
 * - 같은 링크는 문서 ID가 같아 한 번만 (이미 있으면 상태를 건드리지 않음 — 운영자가 처리한 후보 보존)
 * - 이번 실행 안에서 제목이 같은 글(같은 기사 여러 언론사 등)은 하나만
 */

const NAVER_CLIENT_ID = defineSecret("NAVER_CLIENT_ID");
const NAVER_CLIENT_SECRET = defineSecret("NAVER_CLIENT_SECRET");

export const RECENT_DAYS = 14;
const MAX_PAGES = 3; // 검색어·종류마다 최대 300건 (최신순이라 보통 1~2쪽이면 14일을 넘어감)
const PAGE = 100;
const TITLE_MAX = 200;
const JOB_RUN_TTL_DAYS = 30;
const KINDS: NaverKind[] = ["blog", "news"];

const REGIONS = (regionsJson as { regions: { code: string; name: string }[] }).regions;

export type Keyword = { keyword: string; region: string };

/** 검색어 22개 */
export function popupKeywords(): Keyword[] {
  return REGIONS.flatMap((r) => [
    { keyword: `${r.name} 팝업`, region: r.code },
    { keyword: `${r.name} 팝업스토어`, region: r.code },
  ]);
}

/** 제목에 이 이름 중 하나가 있어야 그 지역 후보 (검색어에만 걸린 다른 동네 글 제외) */
export const REGION_ALIASES: Record<string, string[]> = {
  seongsu: ["성수"],
  yongsan: ["용산", "이태원", "한남"],
  hongdae: ["홍대", "연남"],
  hapjeong: ["합정", "망원"],
  songpa: ["송파", "잠실", "롯데월드"],
  jongno: ["종로", "인사동", "익선동", "삼청동", "북촌"],
  euljiro: ["을지로", "명동", "충무로"],
  apgujeong: ["압구정", "청담"],
  sinsa: ["신사", "가로수길"],
  samseong: ["삼성", "코엑스"],
  gangnam: ["강남"],
};

/** 제목에 팝업이 들어간 글만 (검색어만 맞고 상관없는 맛집·데이트 글 제외) */
export const isPopupTitle = (title: string) => /팝업|pop[\s-]?up/i.test(title);

/** 이미 끝난 팝업 기사 ("성료", "마쳐", "종료") */
const ENDED = /성료|마쳐|마무리|종료/;

export type Rejection = "not-popup" | "other-area" | "ended";

/** 후보로 남길 제목인지 */
export function checkTitle(title: string, region: string): Rejection | null {
  if (!isPopupTitle(title)) return "not-popup";
  if (!(REGION_ALIASES[region] ?? []).some((a) => title.includes(a))) return "other-area";
  if (ENDED.test(title)) return "ended";
  return null;
}

/** 문서 ID: 원문 URL의 SHA-1 앞 20자 (db.md 2-9) */
export const candidateId = (url: string) => createHash("sha1").update(url).digest("hex").slice(0, 20);

/** 오늘 포함 최근 n일의 첫날 YYYY-MM-DD */
export function sinceDate(today: string, days = RECENT_DAYS): string {
  const d = new Date(`${today}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() - (days - 1));
  return d.toISOString().slice(0, 10);
}

export type Search = (kind: NaverKind, query: string, start: number) => Promise<SearchHit[]>;

/** 한 검색어·종류: 최신순으로 받다가 기간 밖 글이 나오면 멈춤 */
export async function recentHits(search: Search, kind: NaverKind, query: string, since: string): Promise<{ hits: SearchHit[]; calls: number }> {
  const hits: SearchHit[] = [];
  let calls = 0;
  for (let page = 0; page < MAX_PAGES; page++) {
    calls++;
    const items = await search(kind, query, page * PAGE + 1);
    hits.push(...items.filter((h) => !!h.postedAt && h.postedAt >= since));
    const oldest = items.at(-1)?.postedAt;
    if (items.length < PAGE || !oldest || oldest < since) break;
  }
  return { hits, calls };
}

export type Candidate = Keyword & { title: string; url: string; channel: "naver_blog" | "naver_news"; postedAt?: string };

/** 검색 결과 → 후보 (팝업 제목만, 같은 링크·같은 제목은 처음 것만) */
export function toCandidates(results: { kw: Keyword; kind: NaverKind; hits: SearchHit[] }[]): {
  candidates: Candidate[];
  rejected: Record<Rejection, number>;
  sameUrl: number;
  sameTitle: number;
} {
  const urls = new Set<string>();
  const titles = new Set<string>();
  const candidates: Candidate[] = [];
  const rejected: Record<Rejection, number> = { "not-popup": 0, "other-area": 0, ended: 0 };
  let sameUrl = 0;
  let sameTitle = 0;
  for (const { kw, kind, hits } of results) {
    for (const h of hits) {
      const why = checkTitle(h.title, kw.region);
      if (why) {
        rejected[why]++;
        continue;
      }
      if (urls.has(h.url)) {
        sameUrl++;
        continue;
      }
      urls.add(h.url);
      const key = titleKey(h.title);
      if (key && titles.has(key)) {
        sameTitle++;
        continue;
      }
      if (key) titles.add(key);
      candidates.push({
        ...kw,
        title: Array.from(h.title).slice(0, TITLE_MAX).join(""),
        url: h.url,
        channel: kind === "blog" ? "naver_blog" : "naver_news",
        postedAt: h.postedAt,
      });
    }
  }
  return { candidates, rejected, sameUrl, sameTitle };
}

export type CandidateResult = {
  calls: number;
  recent: number;
  rejected: Record<Rejection, number>;
  sameUrl: number;
  sameTitle: number;
  created: number;
  existing: number;
  byRegion: Record<string, number>;
};

export async function collectPopupCandidatesOnce(opts: { search: Search; today?: string }): Promise<CandidateResult> {
  const since = sinceDate(opts.today ?? seoulToday());
  const results: { kw: Keyword; kind: NaverKind; hits: SearchHit[] }[] = [];
  let calls = 0;
  for (const kw of popupKeywords()) {
    for (const kind of KINDS) {
      const r = await recentHits(opts.search, kind, kw.keyword, since);
      calls += r.calls;
      results.push({ kw, kind, hits: r.hits });
    }
  }

  const { candidates, rejected, sameUrl, sameTitle } = toCandidates(results);
  const result: CandidateResult = {
    calls,
    recent: results.reduce((n, r) => n + r.hits.length, 0),
    rejected,
    sameUrl,
    sameTitle,
    created: 0,
    existing: 0,
    byRegion: {},
  };
  if (candidates.length === 0) return result;

  const db = getFirestore();
  const refs = candidates.map((c) => db.doc(`popupCandidates/${candidateId(c.url)}`));
  const snaps = await db.getAll(...refs);
  const writer = db.bulkWriter();
  snaps.forEach((snap, i) => {
    if (snap.exists) {
      result.existing++;
      return;
    }
    const c = candidates[i];
    writer.create(snap.ref, {
      keyword: c.keyword,
      region: c.region,
      title: c.title,
      url: c.url,
      channel: c.channel,
      ...(c.postedAt ? { postedAt: c.postedAt } : {}),
      collectedAt: FieldValue.serverTimestamp(),
      status: "new",
    });
    result.created++;
    result.byRegion[c.region] = (result.byRegion[c.region] ?? 0) + 1;
  });
  await writer.close();
  return result;
}

export function naverSearch(keys: NaverKeys): Search {
  return (kind, query, start) => searchNaver(kind, query, keys, { start, display: PAGE });
}

export const collectPopupCandidates = onSchedule(
  {
    schedule: "0 7 * * 1",
    timeZone: "Asia/Seoul",
    secrets: [NAVER_CLIENT_ID, NAVER_CLIENT_SECRET],
    retryCount: 1,
    timeoutSeconds: 300,
    memory: "256MiB",
  },
  async (event) => {
    const db = getFirestore();
    const run = db.doc(`jobRuns/collectPopupCandidates_${event.scheduleTime}`);
    const proceed = await db.runTransaction(async (tx) => {
      const prev = await tx.get(run);
      if (prev.exists && !prev.get("error")) return false;
      tx.set(run, {
        name: "collectPopupCandidates",
        scheduledAt: Timestamp.fromDate(new Date(event.scheduleTime)),
        startedAt: FieldValue.serverTimestamp(),
        attempts: (prev.get("attempts") ?? 0) + 1,
        expireAt: Timestamp.fromMillis(Date.now() + JOB_RUN_TTL_DAYS * 86_400_000),
      });
      return true;
    });
    if (!proceed) {
      logger.info("이미 처리했거나 처리 중인 실행이라 건너뜀", { scheduleTime: event.scheduleTime });
      return;
    }

    try {
      const result = await collectPopupCandidatesOnce({
        search: naverSearch({ id: NAVER_CLIENT_ID.value(), secret: NAVER_CLIENT_SECRET.value() }),
      });
      logger.info("팝업 후보 수집 완료", result);
      await run.update({ finishedAt: FieldValue.serverTimestamp(), result });
    } catch (err) {
      logger.error("팝업 후보 수집 실패", { err: String(err) });
      await run.update({ finishedAt: FieldValue.serverTimestamp(), error: String(err) });
      throw err;
    }
  },
);
