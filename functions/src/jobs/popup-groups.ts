import type { Facts } from "./popup-facts";
import { REGION_ALIASES } from "./popup-regions";

/**
 * 팝업 후보 묶기 (FN-02 → db.md popupGroups). 같은 팝업을 다룬 블로그·기사 여러 개를 하나로 묶어
 * 운영자가 "글"이 아니라 "팝업" 단위로 한 번만 판단하게 합니다. AI 없이 제목 단어만 씁니다.
 *
 * 1. 제목 → 단어 (지역명·"팝업"·"후기" 같은 흔한 말, 조사, 날짜, 잘린 마지막 단어 제외)
 * 2. 같은 지역 글들에서 2번 이상 나오고 너무 흔하지 않은 단어만 "구별 단어"
 * 3. 거의 늘 함께 나오는 구별 단어끼리 합침 (오픈AI·챗GPT·닷츠 → 한 팝업)
 * 4. 글은 구별 단어가 가장 많이 겹치는 묶음으로. 최근 묶음(이전 주 수집분)에 맞는 단어가 있으면 그쪽이 먼저
 *
 * 2026-12-14 후보 846건으로 측정: 묶음 321개 (여러 글 묶음 120개 + 글 하나 201개, 성수 193건 → 66개).
 */

const STOP = new Set(
  (
    "팝업 팝업스토어 스토어 popup pop up store 후기 예약방법 방문 방문기 방문후기 다녀왔어요 다녀옴 다녀온 다녀왔다 예약 사전예약 현장 " +
    "오픈 오픈일 오픈런 개최 개설 진행 운영 운영시간 일정 기간 정보 방법 총정리 정리 추천 가볼만한곳 가볼만한 가볼 만한 곳 굿즈 " +
    "위치 주차 입장 이벤트 사은품 할인 한정 한정판 무료 데이트 코스 핫플 서울 서울시 동 역 연다 열어 선봬 선보여 첫 국내 " +
    "오프라인 브랜드 신상 신제품 제품 컬렉션 월 일 년 주말 평일 연말 겨울 크리스마스 홀리데이 오늘 이번 소식 리뷰 솔직후기 " +
    "꿀팁 팁 체험 행사 기념 출시 공개 맞아 함께 위해 기간한정 대기 웨이팅 시간 가격 및 어디 까지 부터 단독 포토 영상 종합 " +
    "the and 성수동 용산구 마포구 성동구 송파구 종로구 중구 강남구 서울숲 연무장길 의 에서 뷰티 혜택 맛집 세일 결국 마을 " +
    "트리 점등 카페 패션 전시 가기 전 꼭 확인 확인할 처음 지금 당장 가지 성공 선착순 수령 구매 구매후기 나들이 소개 모음 " +
    "best top 리스트 투어 놀거리 볼거리 가족 아이 근황 증정 마감 연장 성황 성황리 북적 흥행 개막 개점 열흘간 이틀간 " +
    "3일간 확대 접점 소비자 마련 고객 스탬프 포토존 2026 2027 2028 내돈내산 놀거리 " +
    // 장소 이름: 여러 팝업이 한 건물에 열려 다른 팝업끼리 묶이게 만듦
    "아이파크몰 아이파크 몰 백화점 현대백화점 더현대 더현대서울 롯데백화점 신세계 신세계백화점 롯데월드몰 스타필드 코엑스몰 ifc ifc몰 " +
    "메가스토어 아트리움 본점 본관 지하 층"
  ).split(" "),
);

/** 단어 끝 조사 (3글자 이상 한글 단어만 떼어 냄: "성수동에" → "성수동") */
const PARTICLE = /(에서|으로|까지|부터|에|서|의|을|를|은|는|과|와|도|로|가|이)$/;
const ALL_ALIASES = Object.values(REGION_ALIASES).flat();
const isFiller = (rest: string) => rest === "" || STOP.has(rest) || STOP.has(rest.replace(/(팝업|팝업스토어)$/, ""));

/** 제목 → 비교용 단어 */
export function titleTokens(title: string): string[] {
  let t = title.normalize("NFC").toLowerCase();
  // 검색 결과 제목이 "...."로 잘렸으면 마지막 단어도 잘린 것이라 버림 ("이벤....")
  t = t.replace(/\S*(?:\.{2,}|…)\s*$/, " ").replace(/\.{2,}|…/g, " ");
  const words: { w: string; at: number }[] = [];
  t.split(/[^0-9a-z가-힣]+/).forEach((raw, at) => {
    let w = raw;
    if (!w) return;
    if (/^[가-힣]{3,}$/.test(w) && PARTICLE.test(w)) w = w.replace(PARTICLE, "");
    if (/^[0-9a-z]+[가-힣]{1,2}$/.test(w) && PARTICLE.test(w)) w = w.replace(PARTICLE, ""); // "ai와", "챗gpt부터"
    if (/..(팝업|팝업스토어)$/.test(w)) w = w.replace(/(팝업|팝업스토어)$/, ""); // "챗gpt팝업", "뷰티팝업"
    if (/^\d+$/.test(w) || /^\d+(월|일|년|시|층|주년|곳|개|명|종|차|탄|편|일까지|일부터|일간|주간)$/.test(w)) return;
    if (w.length < 2 || STOP.has(w)) return;
    // "성수", "성수역", "성수팝업", "잠실점팝업스토어", "용산아이파크몰"
    if (ALL_ALIASES.some((a) => w.startsWith(a) && isFiller(w.slice(a.length).replace(/^(동|역|점|구)/, "")))) return;
    words.push({ w, at });
  });
  // 띄어쓰기만 다른 이름도 맞도록 제목에서 바로 이웃한 두 한글 단어를 붙인 것도 넣음 ("기묘한 이야기" ↔ "기묘한이야기")
  const out = new Set(words.map((x) => x.w));
  for (let i = 0; i + 1 < words.length; i++) {
    const [a, b] = [words[i], words[i + 1]];
    if (b.at === a.at + 1 && /^[가-힣]+$/.test(a.w) && /^[가-힣]+$/.test(b.w)) out.add(a.w + b.w);
  }
  return [...out];
}

export type GroupMember = {
  id: string;
  region: string;
  title: string;
  channel: string;
  postedAt?: string;
  facts?: Facts;
};

export type OpenGroup = { id: string; region: string; tokens: string[] };

export type Assignment = {
  /** 이미 있는 묶음에 붙는 글 */
  joins: Map<string, GroupMember[]>;
  /** 새 묶음 (구별 단어 + 글) */
  created: { tokens: string[]; members: GroupMember[] }[];
};

const MERGE_JACCARD = 0.4; // 두 단어가 함께 나온 글 수 / 둘 중 하나라도 나온 글 수
const MAX_TOKENS = 12;

/** 지역별로 묶기 */
export function assignGroups(members: GroupMember[], open: OpenGroup[]): Assignment {
  const joins = new Map<string, GroupMember[]>();
  const created: Assignment["created"] = [];
  const regions = new Set(members.map((m) => m.region));
  for (const region of regions) {
    const r = assignRegion(
      members.filter((m) => m.region === region),
      open.filter((g) => g.region === region),
    );
    for (const [id, list] of r.joins) joins.set(id, [...(joins.get(id) ?? []), ...list]);
    created.push(...r.created);
  }
  return { joins, created };
}

function assignRegion(members: GroupMember[], open: OpenGroup[]): Assignment {
  const docs = members.map((m) => ({ m, tokens: titleTokens(m.title) }));
  const df = new Map<string, number>();
  for (const d of docs) for (const w of d.tokens) df.set(w, (df.get(w) ?? 0) + 1);
  // 이전 묶음의 단어는 이번 글이 1개여도 구별 단어 (지난주 묶음에 이번 주 글 하나가 붙을 수 있게)
  const known = new Set(open.flatMap((g) => g.tokens));
  const cap = Math.max(8, docs.length * 0.15);
  const strong = (w: string) => {
    const n = df.get(w) ?? 0;
    return n <= cap && (n >= 2 || known.has(w));
  };

  // 함께 잘 나오는 단어끼리 합치기 (union-find)
  const parent = new Map<string, string>();
  const find = (x: string): string => {
    const p = parent.get(x) ?? x;
    if (p === x) return x;
    const root = find(p);
    parent.set(x, root);
    return root;
  };
  const co = new Map<string, number>();
  for (const d of docs) {
    const s = d.tokens.filter(strong).sort();
    for (let i = 0; i < s.length; i++) for (let j = i + 1; j < s.length; j++) {
      const k = `${s[i]}\u0000${s[j]}`;
      co.set(k, (co.get(k) ?? 0) + 1);
    }
  }
  for (const [k, c] of co) {
    const [a, b] = k.split("\u0000");
    if (c >= 2 && c / ((df.get(a) ?? 0) + (df.get(b) ?? 0) - c) >= MERGE_JACCARD) parent.set(find(a), find(b));
  }

  const weight = (ws: string[]) => ws.reduce((n, w) => n + (df.get(w) ?? 0), 0);
  const joins = new Map<string, GroupMember[]>();
  const clusters = new Map<string, Doc[]>();
  for (const d of docs) {
    const s = d.tokens.filter(strong);
    // 1) 최근 묶음: 겹치는 단어가 가장 많은 곳
    let best: { id: string; n: number } | null = null;
    for (const g of open) {
      const n = s.filter((w) => g.tokens.includes(w)).length;
      if (n > 0 && (!best || n > best.n)) best = { id: g.id, n };
    }
    if (best) {
      joins.set(best.id, [...(joins.get(best.id) ?? []), d.m]);
      continue;
    }
    // 2) 이번 글끼리: 이 글의 구별 단어가 속한 단어 묶음 중 무게(단어가 나온 글 수 합)가 가장 큰 곳
    //    ("새해 결심, AI와… 오픈AI 챗GPT 팝업"은 흔한 "오픈AI·챗GPT" 쪽으로)
    const score = new Map<string, string[]>();
    for (const w of s) score.set(find(w), [...(score.get(find(w)) ?? []), w]);
    const top = [...score].sort((x, y) => weight(y[1]) - weight(x[1]))[0]?.[0];
    const key = top ?? `\u0000${d.m.id}`; // 구별 단어가 없으면 혼자
    clusters.set(key, [...(clusters.get(key) ?? []), { m: d.m, s }]);
  }

  // 3) 혼자 남은 글: 여러 글 묶음의 글들에 같은 구별 단어가 있으면 그 묶음으로 ("챗GPT팝업 닷생본부" → 챗GPT 묶음)
  const pools = [...clusters].filter(([, c]) => c.length >= 2).map(([k, c]) => [k, new Set(c.flatMap((x) => x.s))] as const);
  for (const [key, c] of [...clusters]) {
    if (c.length !== 1 || c[0].s.length === 0) continue;
    let best: { k: string; w: number } | null = null;
    for (const [k, pool] of pools) {
      const w = weight(c[0].s.filter((t) => pool.has(t)));
      if (w > 0 && (!best || w > best.w)) best = { k, w };
    }
    if (!best) continue;
    clusters.get(best.k)!.push(c[0]);
    clusters.delete(key);
  }

  const created = [...clusters.values()].map((c) => ({ tokens: groupTokens(c), members: c.map((x) => x.m) }));
  return { joins, created };
}

type Doc = { m: GroupMember; s: string[] };

/** 묶음의 구별 단어: 묶음 글 여럿(2개 이상, 20% 이상)에 나온 단어, 많이 나온 순. 글 하나면 그 글의 구별 단어 */
function groupTokens(c: Doc[]): string[] {
  const n = new Map<string, number>();
  for (const x of c) for (const w of x.s) n.set(w, (n.get(w) ?? 0) + 1);
  const min = c.length === 1 ? 1 : Math.max(2, Math.ceil(c.length * 0.2));
  return [...n]
    .filter(([, k]) => k >= min)
    .sort((a, b) => b[1] - a[1])
    .slice(0, MAX_TOKENS)
    .map(([w]) => w);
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
