import { profile, relate, titleTokens, type Profile } from "../../../shared/popup-match";
import type { Facts } from "./popup-facts";

export { titleTokens };

/**
 * 팝업 후보 묶기 (FN-02 → db.md popupGroups). 같은 팝업을 다룬 블로그·기사 여러 개를 하나로 묶어
 * 운영자가 "글"이 아니라 "팝업" 단위로 한 번만 판단하게 합니다. AI 없이 제목 단어와 기간·주소만 씁니다.
 * 같은 팝업인지는 shared/popup-match.ts `relate`가 판단합니다.
 *
 * 1. 글마다 가장 많이 겹치는 묶음(최근 묶음 + 이번에 만든 묶음)에 붙임. 없으면 새 묶음
 * 2. 이번에 만든 묶음끼리 다시 견줘 합침 (글 순서에 따라 갈라진 것)
 *
 * 글이 하나뿐인 묶음도 제목 단어를 저장하고, 새 글이 붙으면 단어를 더합니다. 2026-12-30 전에는 한 번에 2번 이상
 * 나온 단어만 저장해, 매일 하나씩 들어오는 글이 모두 따로 묶음이 됐습니다 (처리 전 묶음 286개 중 216개가 단어 없음).
 */

export type GroupMember = {
  id: string;
  region: string;
  title: string;
  channel: string;
  postedAt?: string;
  facts?: Facts;
};

export type OpenGroup = { id: string; region: string; tokens: string[]; title?: string; votes?: Partial<FactVotes>; decided?: boolean };

export type Assignment = {
  /** 이미 있는 묶음에 붙는 글 */
  joins: Map<string, GroupMember[]>;
  /** 새 묶음 (구별 단어 + 글) */
  created: { tokens: string[]; members: GroupMember[] }[];
};

const MAX_TOKENS = 12;

const memberProfile = (m: GroupMember): Profile =>
  profile({ region: m.region, title: m.title, votes: addVotes(emptyVotes(), m.facts) });

/** 글 묶음의 비교 정보: 단어는 groupTokens로 추린 것만 (한 글에만 나온 말이 다른 팝업을 끌어오지 않게) */
function clusterProfile(members: GroupMember[]): Profile {
  const p = members.map(memberProfile);
  const words = new Set(groupTokens(members));
  return {
    region: members[0].region,
    words,
    titleWords: words,
    names: new Set(p.flatMap((x) => [...x.names]).filter((w) => words.has(w))),
    votes: members.reduce((v, m) => addVotes(v, m.facts), emptyVotes()),
    roundup: p[0].roundup,
    decided: false,
  };
}

export function assignGroups(members: GroupMember[], open: OpenGroup[]): Assignment {
  const joins = new Map<string, GroupMember[]>();
  const targets = open.map((g) => ({ id: g.id, p: profile(g) }));
  const fresh = cluster(members);
  const left: GroupMember[] = [];
  for (const c of fresh) {
    for (const m of c.members) {
      const p = memberProfile(m);
      const old = best(p, targets);
      // 이미 처리한 묶음보다 새 글끼리 훨씬 잘 맞으면 새 글 쪽 ("산엑스 유니버스 키이로이토리 목욕탕"은 지난 "산엑스 유니버스 리락쿠마"가 아님)
      const own = c.members.length > 1 ? (relate(p, c.p)?.shared.length ?? 0) : 0;
      if (old && !(old.t.p.decided && own >= old.shared + 2)) joins.set(old.t.id, [...(joins.get(old.t.id) ?? []), m]);
      else left.push(m);
    }
  }
  return { joins, created: cluster(left).map((c) => ({ tokens: groupTokens(c.members), members: c.members })) };
}

type Cluster = { members: GroupMember[]; p: Profile };

/** 새 글끼리 묶기. 다 붙인 뒤 묶음끼리 다시 견줘, 글 순서 때문에 갈라진 것을 합침 */
function cluster(members: GroupMember[]): Cluster[] {
  const list: Cluster[] = [];
  for (const m of members) {
    const c = best(memberProfile(m), list)?.t;
    if (c) {
      c.members.push(m);
      c.p = clusterProfile(c.members);
    } else list.push({ members: [m], p: clusterProfile([m]) });
  }
  for (let i = 0; i < list.length; i++) {
    for (let j = i + 1; j < list.length; j++) {
      if (relate(list[i].p, list[j].p)?.kind !== "same") continue;
      list[i].members.push(...list[j].members);
      list[i].p = clusterProfile(list[i].members);
      list.splice(j, 1);
      j = i; // 단어가 바뀌었으니 처음부터 다시 견줌
    }
  }
  return list;
}

/** 같은 팝업인 것 중 처리 전 묶음 먼저(숨기는 쪽보다 보여 주는 쪽), 그다음 겹치는 단어가 가장 많은 곳 */
function best<T extends { p: Profile }>(p: Profile, list: T[]): { t: T; shared: number } | null {
  const rank = (x: { t: T; shared: number }) => x.shared + (x.t.p.decided ? 0 : 1000);
  let found: { t: T; shared: number } | null = null;
  for (const t of list) {
    const r = relate(p, t.p);
    if (r?.kind !== "same") continue;
    const next = { t, shared: r.shared.length };
    if (!found || rank(next) > rank(found)) found = next;
  }
  return found;
}

/** 묶음의 구별 단어: 글 여럿(2개 이상, 20% 이상)에 나온 단어, 많이 나온 순. 글 하나면 그 글의 단어 모두 */
export function groupTokens(members: GroupMember[]): string[] {
  const n = new Map<string, number>();
  for (const m of members) for (const w of titleTokens(m.title)) n.set(w, (n.get(w) ?? 0) + 1);
  const min = members.length === 1 ? 1 : Math.max(2, Math.ceil(members.length * 0.2));
  return [...n]
    .filter(([, k]) => k >= min)
    .sort((a, b) => b[1] - a[1])
    .slice(0, MAX_TOKENS)
    .map(([w]) => w);
}

/** 새 글이 붙은 묶음의 단어: 있던 단어 + 묶음 제목이나 다른 새 글에도 나온 단어 */
export function addTokens(tokens: string[], title: string, members: GroupMember[]): string[] {
  const n = new Map<string, number>();
  for (const t of [title, ...members.map((m) => m.title)]) for (const w of titleTokens(t)) n.set(w, (n.get(w) ?? 0) + 1);
  const more = [...n].filter(([, k]) => k >= 2).sort((a, b) => b[1] - a[1]).map(([w]) => w);
  return [...new Set([...tokens, ...more])].slice(0, MAX_TOKENS);
}

/** 묶음 문서에 쌓는 사실 정보 표: 값 → 그 값을 말한 글 수 */
export type FactVotes = { start: Record<string, number>; end: Record<string, number>; address: Record<string, number>; hours: Record<string, number> };

export const emptyVotes = (): FactVotes => ({ start: {}, end: {}, address: {}, hours: {} });

export function addVotes(votes: FactVotes, facts: Facts | undefined): FactVotes {
  if (!facts) return votes;
  const next: FactVotes = { start: { ...votes.start }, end: { ...votes.end }, address: { ...votes.address }, hours: { ...votes.hours } };
  for (const k of ["start", "end", "address", "hours"] as const) {
    const v = facts[k];
    if (v) next[k][v] = (next[k][v] ?? 0) + 1;
  }
  return next;
}

/** 가장 많은 글이 말한 값 (같으면 먼저 나온 값). 관리자 웹 lib/candidates.ts `topFact`와 같은 규칙 */
export function topVote(votes: Record<string, number> | undefined): string | undefined {
  return Object.entries(votes ?? {}).sort((a, b) => b[1] - a[1])[0]?.[0];
}

/** 글에서 찾은 끝나는 날이 지난 묶음 (관리자 웹 `looksEnded`와 같은 판단) */
export function endedBy(votes: Partial<FactVotes> | undefined, today: string): boolean {
  const end = topVote(votes?.end);
  return !!end && end < today;
}

/** 대표 제목: 기사 제목이 있으면 기사, 없으면 가장 먼저 올라온 글 */
export function pickTitle(members: GroupMember[]): string {
  const sorted = [...members].sort((a, b) => (a.postedAt ?? "9").localeCompare(b.postedAt ?? "9"));
  return (sorted.find((m) => m.channel === "naver_news") ?? sorted[0]).title;
}
