import { createHash } from "node:crypto";
import { FieldValue, getFirestore, type Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { defineSecret } from "firebase-functions/params";
import { onSchedule } from "firebase-functions/scheduler";
import { startRun } from "../lib/job-run";
import { popupCategory } from "../../../shared/candidate-categories";
import regionsJson from "../../../shared/regions.json";
import { searchNaver, type NaverKeys, type NaverKind, type SearchHit } from "../lib/naver";
import { titleKey } from "./dedupe";
import { extractFacts, type Facts } from "./popup-facts";
import { addTokens, addVotes, assignGroups, emptyVotes, endedBy, pickTitle, type FactVotes, type GroupMember } from "./popup-groups";
import { isRoundup } from "../../../shared/popup-match";
import { REGION_ALIASES } from "../../../shared/popup-regions";
import { seoulToday } from "./seoul-events";

/**
 * FN-02 팝업 후보 수집 (api.md 5-1, blueprint "팝업 수집 절차"). 매일 08:00 (서울).
 *
 * 12개 지역 × "팝업"·"팝업스토어" + 건물 이름(더현대서울·IFC몰) "팝업" = 검색어 26개 → 네이버 블로그·뉴스(EXT-03) 최신순
 * → 최근 14일 글 중 제목에 "팝업"과 그 지역 이름(별칭 포함)이 있고, 끝난 팝업(성료·종료) 기사가 아닌 것만
 *   (2026-12-14 실제 측정: 이 조건 없이 2주 1,471건 → 지역 이름 조건으로 842건)
 * → popupCandidates/{URL 해시}에 status "new"로 저장
 * → 같은 팝업을 다룬 글끼리 popupGroups로 묶음 (popup-groups.ts). 운영자는 묶음 단위로 판단합니다 (ADM-03).
 * 제목·링크·게시일과, 검색 요약에서 뽑은 사실 정보(기간·주소·운영 시간, popup-facts.ts)만 저장합니다.
 * 요약 문장·본문·사진·작성자는 저장하지 않습니다.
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
const KINDS: NaverKind[] = ["blog", "news"];

const REGIONS = (regionsJson as { regions: { code: string; name: string }[] }).regions;

export type Keyword = { keyword: string; region: string };

/**
 * 지역 이름 없이 건물 이름으로 많이 쓰는 곳 → 따로 "○○ 팝업"으로 찾음 (2026-12-26 여의도 추가).
 * 찾은 글도 제목에 그 지역 별칭(REGION_ALIASES)이 있어야 후보가 됩니다.
 */
export const EXTRA_POPUP_PLACES: Keyword[] = [
  { keyword: "더현대서울", region: "yeouido" },
  { keyword: "IFC몰", region: "yeouido" },
];

/** 검색어: 지역마다 "팝업"·"팝업스토어" 2개 + 건물 이름 "팝업" */
export function popupKeywords(): Keyword[] {
  return [
    ...REGIONS.flatMap((r) => [
      { keyword: `${r.name} 팝업`, region: r.code },
      { keyword: `${r.name} 팝업스토어`, region: r.code },
    ]),
    ...EXTRA_POPUP_PLACES.map((p) => ({ keyword: `${p.keyword} 팝업`, region: p.region })),
  ];
}

export { REGION_ALIASES };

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

export type Candidate = Keyword & {
  title: string;
  url: string;
  channel: "naver_blog" | "naver_news";
  postedAt?: string;
  facts?: Facts;
};

/** 검색 결과 → 후보 (팝업 제목만, 같은 링크·같은 제목은 처음 것만). 요약에서는 사실 정보만 뽑고 요약 자체는 버림 */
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
      const facts = extractFacts(h.title, h.snippet, h.postedAt);
      candidates.push({
        ...kw,
        title: Array.from(h.title).slice(0, TITLE_MAX).join(""),
        url: h.url,
        channel: kind === "blog" ? "naver_blog" : "naver_news",
        postedAt: h.postedAt,
        ...(facts ? { facts } : {}),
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
  withFacts: number;
  byRegion: Record<string, number>;
} & GroupResult;

export async function collectPopupCandidatesOnce(opts: { search: Search; today?: string }): Promise<CandidateResult> {
  const today = opts.today ?? seoulToday();
  const since = sinceDate(today);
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
  const counts = {
    calls,
    recent: results.reduce((n, r) => n + r.hits.length, 0),
    rejected,
    sameUrl,
    sameTitle,
    created: 0,
    existing: 0,
    withFacts: candidates.filter((c) => c.facts).length,
    byRegion: {} as Record<string, number>,
  };

  const db = getFirestore();
  if (candidates.length > 0) {
    const refs = candidates.map((c) => db.doc(`popupCandidates/${candidateId(c.url)}`));
    const snaps = await db.getAll(...refs);
    const writer = db.bulkWriter();
    snaps.forEach((snap, i) => {
      const c = candidates[i];
      if (snap.exists) {
        counts.existing++;
        // 아직 묶기 전인 예전 후보(사실 정보 도입 전 수집분)에는 이번에 뽑은 사실 정보를 채움
        if (c.facts && !snap.get("facts") && !snap.get("groupId") && snap.get("status") === "new") {
          writer.update(snap.ref, { facts: c.facts });
        }
        return;
      }
      writer.create(snap.ref, {
        keyword: c.keyword,
        region: c.region,
        title: c.title,
        url: c.url,
        channel: c.channel,
        ...(c.postedAt ? { postedAt: c.postedAt } : {}),
        ...(c.facts ? { facts: c.facts } : {}),
        collectedAt: FieldValue.serverTimestamp(),
        status: "new",
      });
      counts.created++;
      counts.byRegion[c.region] = (counts.byRegion[c.region] ?? 0) + 1;
    });
    await writer.close();
  }

  return { ...counts, ...(await groupCandidates(db, today)) };
}

/** 최근 이 기간 안에 글이 있었던 묶음에만 새 글을 붙임 (같은 브랜드의 몇 달 뒤 새 팝업은 새 묶음) */
export const GROUP_OPEN_DAYS = 45;
/**
 * 처리하지 않은 묶음은 마지막 글 이후 이 기간이 지나면 "expired" (목록에서 빠짐, 새 글이 붙으면 다시 열림).
 * 글에서 찾은 끝나는 날이 지난 묶음도 바로 "expired" (새 글이 붙어도 다시 열지 않음: 끝난 뒤 후기 글).
 */
export const GROUP_EXPIRE_DAYS = 28;

export type GroupResult = { grouped: number; joined: number; groupsCreated: number; groupsExpired: number; roundups: number };

type GroupSummary = {
  count: number;
  newsCount: number;
  firstPostedAt: string;
  lastPostedAt: string;
  votes: FactVotes;
};

/** 묶음 숫자·기간·사실 정보 표에 새 글을 더함 */
export function summarize(prev: GroupSummary | null, members: GroupMember[], today: string): GroupSummary {
  const dates = members.map((m) => m.postedAt ?? today);
  return {
    count: (prev?.count ?? 0) + members.length,
    newsCount: (prev?.newsCount ?? 0) + members.filter((m) => m.channel === "naver_news").length,
    firstPostedAt: [prev?.firstPostedAt ?? "9999", ...dates].sort()[0],
    lastPostedAt: [prev?.lastPostedAt ?? "0000", ...dates].sort().at(-1)!,
    votes: members.reduce((v, m) => addVotes(v, m.facts), prev?.votes ?? emptyVotes()),
  };
}

/** 새 글을 붙여 볼 묶음 목록: 최근 묶음 + 삭제한 묶음 (겹치면 하나만) */
export function groupsToMatch<T extends { id: string }>(recent: T[], deleted: T[]): T[] {
  const ids = new Set(recent.map((d) => d.id));
  return [...recent, ...deleted.filter((d) => !ids.has(d.id))];
}

/**
 * 목록에 보이지 않을 묶음인지: 모음글("1월 성수 팝업 15곳 총정리")은 팝업 하나가 아니고, 이미 본 팝업들을
 * 매일 새 글로 다시 나열하므로 숨깁니다 (2027-01-02). 문서는 expired로 남습니다.
 * 새로 만드는 묶음에만 적용합니다 (이미 목록에 있는 것은 운영자가 처리).
 */
export const isHiddenRoundup = (g: { title?: string; count?: number }) => (g.count ?? 1) === 1 && isRoundup(g.title ?? "");

/**
 * 아직 묶음이 없는 새 후보를 묶음(popupGroups)에 넣고, 오래 처리하지 않은 묶음은 expired로.
 * 이미 처리한 묶음(등록함·이미 있음·팝업 아님)에 붙는 새 글은 묶음 상태를 그대로 따름 → 같은 팝업을 다시 보지 않음.
 */
export async function groupCandidates(db: Firestore, today: string): Promise<GroupResult> {
  const result: GroupResult = { grouped: 0, joined: 0, groupsCreated: 0, groupsExpired: 0, roundups: 0 };
  const fresh = await db.collection("popupCandidates").where("status", "==", "new").get();
  const members: GroupMember[] = fresh.docs
    .filter((d) => !d.get("groupId"))
    .map((d) => ({
      id: d.id,
      region: d.get("region"),
      title: d.get("title"),
      channel: d.get("channel"),
      postedAt: d.get("postedAt"),
      facts: d.get("facts"),
    }));

  // 새 글을 붙여 볼 묶음: 최근 글이 있는 묶음 + 운영자가 삭제한 묶음(기간 상관없이).
  // 삭제한 팝업에 한참 뒤 새 기사가 나와도 새 묶음으로 다시 올라오지 않고 삭제 상태를 따름
  const [recent, deleted] = await Promise.all([
    db.collection("popupGroups").where("lastPostedAt", ">=", sinceDate(today, GROUP_OPEN_DAYS)).get(),
    db.collection("popupGroups").where("status", "==", "deleted").get(),
  ]);
  const open = groupsToMatch(recent.docs, deleted.docs);
  const openById = new Map(open.map((d) => [d.id, d]));
  const { joins, created } = assignGroups(
    members,
    open.map((d) => ({
      id: d.id,
      region: d.get("region"),
      title: d.get("title"),
      tokens: d.get("tokens") ?? [],
      votes: d.get("votes"),
      decided: !["new", "expired"].includes(d.get("status")),
    })),
  );

  const writer = db.bulkWriter();
  const now = FieldValue.serverTimestamp();
  /** 이번에 새 글이 붙은 묶음의 갱신된 사실 정보 (아래 만료 판단에 씀, bulkWriter가 아직 쓰기 전이라) */
  const joinedVotes = new Map<string, FactVotes>();
  for (const [groupId, list] of joins) {
    const g = openById.get(groupId)!;
    const status = g.get("status") as string;
    const summary = summarize(g.data() as GroupSummary, list, today);
    joinedVotes.set(groupId, summary.votes);
    const reopen = status === "expired" && !endedBy(summary.votes, today);
    writer.update(g.ref, {
      ...summary,
      tokens: addTokens(g.get("tokens") ?? [], g.get("title") ?? "", list),
      ...(reopen ? { status: "new" } : {}),
      updatedAt: now,
    });
    const decided = !reopen && status !== "new";
    // 처리 전 묶음인데 이번 글로 끝난 것이 확인됨 → 묶음은 아래에서 expired로, 새 글도 함께
    const endsNow = status === "new" && endedBy(summary.votes, today);
    const eventId = g.get("eventId");
    for (const m of list) {
      writer.update(db.doc(`popupCandidates/${m.id}`), {
        groupId,
        ...(decided ? { status, reviewedAt: now, ...(eventId ? { eventId } : {}) } : endsNow ? { status: "expired" } : {}),
      });
    }
    result.joined += list.length;
  }
  for (const c of created) {
    const ref = db.collection("popupGroups").doc();
    const summary = summarize(null, c.members, today);
    const title = pickTitle(c.members);
    const roundup = isHiddenRoundup({ title, count: c.members.length });
    const ended = roundup || endedBy(summary.votes, today);
    if (roundup) result.roundups++;
    // 분류는 만들 때 한 번 (제목·구별 단어는 새 글이 붙어도 그대로라 다시 매기지 않음 → 운영자가 고친 값도 지켜짐)
    const { genre, hints: genreHints } = popupCategory(title, c.tokens);
    writer.create(ref, {
      region: c.members[0].region,
      title,
      tokens: c.tokens,
      genre,
      genreHints,
      ...summary,
      status: ended ? "expired" : "new",
      createdAt: now,
      updatedAt: now,
    });
    for (const m of c.members) {
      writer.update(db.doc(`popupCandidates/${m.id}`), { groupId: ref.id, ...(ended ? { status: "expired" } : {}) });
    }
    result.groupsCreated++;
    if (ended) result.groupsExpired++;
  }
  result.grouped = members.length;

  // 처리 안 한 묶음 중 오래됐거나(마지막 글 후 28일) 끝난(글에서 찾은 끝나는 날이 지남) 것
  const staleBefore = sinceDate(today, GROUP_EXPIRE_DAYS);
  const pending = await db.collection("popupGroups").where("status", "==", "new").get();
  const toExpire = pending.docs.filter((g) =>
    joinedVotes.has(g.id)
      ? endedBy(joinedVotes.get(g.id), today) // 이번에 새 글이 붙은 묶음은 끝났을 때만
      : (g.get("lastPostedAt") as string) < staleBefore || endedBy(g.get("votes"), today),
  );
  for (const g of toExpire) {
    writer.update(g.ref, { status: "expired", updatedAt: now });
    const list = await db.collection("popupCandidates").where("groupId", "==", g.id).get();
    for (const m of list.docs) if (m.get("status") === "new") writer.update(m.ref, { status: "expired" });
    result.groupsExpired++;
  }
  await writer.close();
  return result;
}

export function naverSearch(keys: NaverKeys): Search {
  return (kind, query, start) => searchNaver(kind, query, keys, { start, display: PAGE });
}

export const collectPopupCandidates = onSchedule(
  {
    // 매일 오전 8시 (2026-12-26부터, 그 전에는 월·목 7시)
    schedule: "0 8 * * *",
    timeZone: "Asia/Seoul",
    secrets: [NAVER_CLIENT_ID, NAVER_CLIENT_SECRET],
    retryCount: 1,
    timeoutSeconds: 300,
    memory: "256MiB",
  },
  async (event) => {
    // 같은 예정 시각의 실행은 한 번만, 실패한 실행은 재시도 허용 (lib/job-run.ts)
    const run = await startRun("collectPopupCandidates", event.scheduleTime);
    if (!run) {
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
