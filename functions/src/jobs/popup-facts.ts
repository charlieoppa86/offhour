/**
 * 팝업 후보 글에서 사실 정보만 뽑기 (FN-02). 네이버 검색 결과의 제목과 요약(description)을 읽지만
 * **요약 문장은 저장하지 않고** 아래 값만 남깁니다: 기간(시작·끝), 도로명 주소, 운영 시간.
 * 운영자가 공식 출처에서 확인할 때 쓰는 단서이고, 앱에 그대로 싣지 않습니다.
 *
 * 예) "기간 12월 18일(금)~27일(일) 시간 매일 오전 11시~오후 9시 장소 서울 성동구 연무장길 31-1"
 *   → { start: "2026-12-18", end: "2026-12-27", hours: "11:00~21:00", address: "서울 성동구 연무장길 31-1" }
 */

export type Facts = { start?: string; end?: string; address?: string; hours?: string };

const MAX_SPAN_DAYS = 366;
const PAST_LIMIT_DAYS = 60; // 게시일보다 이만큼 전에 끝난 기간은 다른 이야기로 보고 버림

type Ymd = { y: number; m: number; d: number };
type Base = Ymd;

const pad = (n: number) => String(n).padStart(2, "0");
const iso = (v: Ymd) => `${v.y}-${pad(v.m)}-${pad(v.d)}`;
const valid = (v: Ymd) => {
  if (v.m < 1 || v.m > 12 || v.d < 1) return false;
  return v.d <= new Date(Date.UTC(v.y, v.m, 0)).getUTCDate();
};
const days = (a: string, b: string) => (Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86_400_000;

/** 연도 없는 월·일: 게시일 기준 가장 가까운 해 (12월 글의 "1월 10일"은 다음 해) */
function withYear(m: number, d: number, base: Base, year?: number): Ymd {
  if (year !== undefined) return { y: year < 100 ? 2000 + year : year, m, d };
  let y = base.y;
  if (m - base.m <= -6) y++;
  else if (m - base.m >= 6) y--;
  return { y, m, d };
}

// 날짜 하나: "2026년 12월 2일", "26년 12월 11일", "12월 18일", "2026.12.11", "12.18", "12/1"
// 요일 표기 "(금)"는 뒤에서 함께 먹음. 일만 있는 "27일"은 따로.
const Y = String.raw`(?:(\d{4}|\d{2})\s*[년.\/-]\s*)?`;
const MD = String.raw`(\d{1,2})\s*(?:월\s*(\d{1,2})\s*일|[.\/](\d{1,2})(?![\d.]))`;
const DOW = String.raw`(?:\s*\(\s*[월화수목금토일](?:요일)?\s*\)|\s+[월화수목금토일]요일)?`;
const FULL = `${Y}${MD}${DOW}`;
const DAY = String.raw`(\d{1,2})\s*일${DOW}`;
/** 범위 끝의 일: "27일", 점·빗금 표기 뒤에는 "12/17~20"처럼 "일" 없이도 */
const DAY_END = String.raw`(\d{1,2})(?:\s*일${DOW}|(?![\d:.\/]))`;
const SEP = String.raw`\s*[~\-–～]\s*`;

type Part = { year?: number; m?: number; d: number };

/** FULL의 그룹 4개(연·월·일(월일)·일(점))를 i번째부터 읽기 */
function full(g: (string | undefined)[], i: number): Part {
  const [year, m, d1, d2] = g.slice(i, i + 4);
  return { year: year ? Number(year) : undefined, m: Number(m), d: Number(d1 ?? d2) };
}

const RANGE_PATTERNS: { re: RegExp; read: (g: (string | undefined)[]) => [Part | null, Part] }[] = [
  // 12월 18일(금)~27일(일), 2026년 12월 2일 ~ 12월 31일, 12/1~12/28, 12월 14일부터 18일까지
  {
    re: new RegExp(`${FULL}(?:${SEP}|\\s*부터\\s*)(?:${FULL}|${DAY_END})`, "g"),
    read: (g) => [full(g, 1), g[6] !== undefined ? full(g, 5) : { d: Number(g[9]) }],
  },
  // 18일부터 27일까지 (월 없음 → 게시일 달)
  {
    re: new RegExp(`(?<![\\d.\\/]|월\\s*)${DAY}(?:${SEP}|\\s*부터\\s*)(?:${FULL}|${DAY})`, "g"),
    read: (g) => [{ d: Number(g[1]) }, g[3] !== undefined ? full(g, 2) : { d: Number(g[6]) }],
  },
  // 끝만: ~2027년 1월 10일, 12월 28일까지, 내년 1월 31일까지
  {
    re: new RegExp(`(?:[~～]\\s*${FULL}|${FULL}\\s*까지)`, "g"),
    read: (g) => [null, g[2] !== undefined ? full(g, 1) : full(g, 5)],
  },
];

/** 앞에 "지난"이 붙은 날짜는 이미 지난 다른 행사 이야기라 버림 */
const isPastMention = (text: string, index: number) => /지난\s*(?:달\s*)?$/.test(text.slice(Math.max(0, index - 6), index));

function toYmd(p: Part, base: Base, ref?: Ymd): Ymd {
  if (p.m === undefined) {
    // 일만 있음: 시작이 있으면 그 달(끝이 앞서면 다음 달), 없으면 게시일 달
    const r = ref ?? base;
    let v = { y: r.y, m: r.m, d: p.d };
    if (ref && p.d < ref.d) v = r.m === 12 ? { y: r.y + 1, m: 1, d: p.d } : { y: r.y, m: r.m + 1, d: p.d };
    return v;
  }
  if (p.year === undefined && ref) {
    // 끝 날짜에 연도가 없으면 시작 연도 기준 (12월~1월이면 다음 해)
    return { y: p.m < ref.m ? ref.y + 1 : ref.y, m: p.m, d: p.d };
  }
  return withYear(p.m, p.d, base, p.year);
}

export function extractPeriod(text: string, postedAt: string): { start?: string; end?: string } {
  const [by, bm, bd] = postedAt.split("-").map(Number);
  const base: Base = { y: by, m: bm, d: bd };
  const nextYear = /내년/.test(text);
  // 앞 패턴이 이미 읽은 자리(버린 것 포함)는 뒤 패턴이 다시 읽지 않음: "2023년 10월 20일~11월 26일"의 끝만 다시 읽어 올해로 착각하지 않게
  const seen: [number, number][] = [];
  for (const { re, read } of RANGE_PATTERNS) {
    for (const match of text.matchAll(re)) {
      const at = match.index ?? 0;
      const span: [number, number] = [at, at + match[0].length];
      if (seen.some(([a, b]) => span[0] < b && a < span[1])) continue;
      seen.push(span);
      if (isPastMention(text, at)) continue;
      const [a, b] = read([...match]);
      const start = a ? toYmd(a, base) : undefined;
      let end = toYmd(b, base, start);
      if (!start && nextYear && b.year === undefined && b.m !== undefined) end = { ...end, y: base.y + 1 };
      if ((start && !valid(start)) || !valid(end)) continue;
      const s = start && iso(start);
      const e = iso(end);
      if (s && (days(s, e) < 0 || days(s, e) > MAX_SPAN_DAYS)) continue;
      if (days(e, postedAt) > PAST_LIMIT_DAYS) continue;
      return s ? { start: s, end: e } : { end: e };
    }
  }
  return {};
}

/** "서울 성동구 연무장길 31-1", "서울특별시 용산구 한강대로23길 55" → "서울 ○○구 ○○로 n" */
const ADDRESS = /서울(?:특별시|시)?\s+([가-힣]+구)\s+([가-힣0-9]+(?:로|길)(?:\s?\d+(?:번)?[가-힣]?길)?)\s*(\d+(?:-\d+)?)(?!\d)/;

export function extractAddress(text: string): string | undefined {
  const m = text.match(ADDRESS);
  return m ? `서울 ${m[1]} ${m[2]} ${m[3]}` : undefined;
}

function hm(meridiem: string | undefined, h: number, min = 0): string | null {
  let hour = h;
  if (meridiem === "오후" && hour < 12) hour += 12;
  if (meridiem === "오전" && hour === 12) hour = 0;
  if (hour > 24 || min > 59 || (hour === 24 && min > 0)) return null;
  return `${pad(hour)}:${pad(min)}`;
}

const HOURS_CLOCK = /(?<!\d)(\d{1,2}):(\d{2})\s*[~\-–～]\s*(\d{1,2}):(\d{2})(?!\d)/;
const HOURS_KO = /(오전|오후)?\s*(\d{1,2})시(?:\s*(\d{1,2})분|\s*(반))?\s*(?:[~\-–～]|부터)\s*(오전|오후)?\s*(\d{1,2})시(?:\s*(\d{1,2})분|\s*(반))?/;

/** "10:30 - 20:30", "오전 11시~오후 9시", "오전 10시 30분부터 오후 10시까지" → "HH:MM~HH:MM" */
export function extractHours(text: string): string | undefined {
  const c = text.match(HOURS_CLOCK);
  if (c) {
    const a = hm(undefined, Number(c[1]), Number(c[2]));
    const b = hm(undefined, Number(c[3]), Number(c[4]));
    if (a && b && a < b) return `${a}~${b}`;
  }
  const k = text.match(HOURS_KO);
  if (k) {
    const a = hm(k[1], Number(k[2]), k[4] ? 30 : Number(k[3] ?? 0));
    const b = hm(k[5] ?? (k[1] === "오전" && Number(k[6]) < Number(k[2]) ? "오후" : k[1]), Number(k[6]), k[8] ? 30 : Number(k[7] ?? 0));
    if (a && b && a < b) return `${a}~${b}`;
  }
  return undefined;
}

/** 제목 + 요약에서 사실 정보만. 하나도 없으면 undefined */
export function extractFacts(title: string, snippet: string | undefined, postedAt: string | undefined): Facts | undefined {
  const text = `${title} ${snippet ?? ""}`;
  const facts: Facts = {
    ...(postedAt ? extractPeriod(text, postedAt) : {}),
    address: extractAddress(text),
    hours: extractHours(text),
  };
  for (const k of Object.keys(facts) as (keyof Facts)[]) if (facts[k] === undefined) delete facts[k];
  return Object.keys(facts).length ? facts : undefined;
}
