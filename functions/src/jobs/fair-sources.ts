import { createHash } from "node:crypto";
import type { FairAudience, FairVenue } from "../../../shared/fair-venues";
import { decodeEntities } from "../lib/html";

/**
 * FN-05 박람회 후보: 세 전시장 공식 홈페이지의 행사 일정 페이지를 읽는 파서 (2026-12-16 실제 페이지로 확인).
 * 세 곳 모두 공개 API가 없어 HTML을 읽습니다 (robots.txt 허용 확인). 바뀌면 여기만 고칩니다.
 *
 * - 코엑스: /event/full-schedules/ (분류·기간 GET 파라미터, var_page로 넘김) → 상세 /exhibitions/{slug}/
 * - 세텍: /front/schedule/list.do?pageIndex= → 상세 /front/schedule/view.do?sIdx=
 * - 킨텍스: /web/ko/event/list.do (기간 GET 파라미터) → 상세 /web/ko/event/view.do?seq=
 *   (킨텍스 홈페이지에는 보통 한두 달 뒤 행사까지만 올라옴)
 *
 * 행사 사실 정보(행사명·기간·장소·관람 시간·입장료·주최·홈페이지)만 읽습니다.
 * 담당자 이름·이메일·전화번호 같은 개인정보는 읽지 않습니다.
 */

export type FairListing = {
  venue: FairVenue;
  /** 전시장 안의 행사 번호 (코엑스는 상세 주소 해시) */
  sourceId: string;
  /** 상세 페이지 주소 */
  url: string;
  title: string;
  startDate: string;
  endDate: string;
  /** 관람 장소 (Hall C, 제1전시실, 전시홀 6B 등) */
  hall?: string;
  /** 전시장이 붙인 분류 (Exhibition, Pop-up/Event, 전시회, 문화행사 등) */
  kind?: string;
  /** 포스터 이미지 주소 (없거나 기본 이미지면 비움) */
  imageUrl?: string;
};

export type FairDetail = {
  hours?: string;
  fee?: string;
  organizer?: string;
  homepage?: string;
};

export const COEX = "https://www.coex.co.kr";
export const SETEC = "https://www.setec.or.kr";
export const KINTEX = "https://www.kintex.com";

const stripComments = (html: string) => html.replace(/<!--[\s\S]*?-->/g, "");

/** 태그를 지우고 공백을 하나로 */
export function plain(html: string): string {
  return decodeEntities(html.replace(/<br\s*\/?>/gi, " ").replace(/<[^>]+>/g, " "))
    .replace(/\s+/g, " ")
    .trim();
}

const nonEmpty = (v: string | undefined | null) => {
  const t = v?.trim();
  return t ? t : undefined;
};

/** "2026.12.18 - 2026.12.19", "2026-12-17 ~ 2026-12-20", "2026.12.19~2026.12.20" → 시작·종료일 */
export function parsePeriod(text: string): { startDate: string; endDate: string } | null {
  const dates = [...text.matchAll(/(\d{4})\s*[.\-/]\s*(\d{1,2})\s*[.\-/]\s*(\d{1,2})/g)]
    .slice(0, 2)
    .map(([, y, m, d]) => `${y}-${m.padStart(2, "0")}-${d.padStart(2, "0")}`);
  // 없는 날짜(2월 30일 등)가 하나라도 있으면 기간 전체를 믿지 않음
  const valid = (iso: string) => {
    const t = Date.parse(`${iso}T00:00:00Z`);
    return !Number.isNaN(t) && new Date(t).toISOString().startsWith(iso);
  };
  if (dates.length === 0 || !dates.every(valid)) return null;
  const startDate = dates[0];
  const endDate = dates[1] ?? dates[0];
  return endDate >= startDate ? { startDate, endDate } : null;
}

/** 상대 주소 → 절대 주소. 기본 이미지는 버림 */
function absolute(base: string, src: string | undefined): string | undefined {
  if (!src) return undefined;
  try {
    return new URL(decodeEntities(src), base).toString();
  } catch {
    return undefined;
  }
}

/** "beaverrocks.com" → "https://beaverrocks.com". 주소가 아니면 버림 */
export function normalizeHomepage(raw: string | undefined): string | undefined {
  const t = raw?.trim().replace(/\s+/g, "");
  if (!t || t === "-" || t === "--") return undefined;
  const withScheme = /^https?:\/\//i.test(t) ? t : `https://${t}`;
  try {
    const u = new URL(withScheme);
    return u.hostname.includes(".") ? u.toString() : undefined;
  } catch {
    return undefined;
  }
}

const imgSrc = (block: string) => block.match(/<img\b[^>]*\ssrc=["']([^"']+)["']/i)?.[1];

// ── 코엑스 ─────────────────────────────────────────────

/** 일정 목록에서 읽을 분류: Exhibition(8), Pop-up/Event(10). Convention(9)은 학회·설명회라 뺌 */
export const COEX_TYPES = ["8", "10"] as const;

const dotted = (iso: string) => iso.replaceAll("-", ".");

export function coexListUrl(type: string, page: number, from: string, to: string): string {
  const q = new URLSearchParams({
    search_keyword: "",
    search_type: type,
    search_start_date: dotted(from),
    search_end_date: dotted(to),
    search_dept: "",
    list_type: "LIST",
    var_page: String(page),
  });
  return `${COEX}/event/full-schedules/?${q}`;
}

const sha = (s: string) => createHash("sha1").update(s).digest("hex").slice(0, 16);

export function parseCoexList(html: string): FairListing[] {
  const out: FairListing[] = [];
  for (const [, href, block] of html.matchAll(/<a href=['"]([^'"]+)['"] class=['"]BlogEventItem-link['"]>([\s\S]*?)<\/a>/g)) {
    const url = decodeEntities(href).split("?")[0];
    const title = plain(block.match(/BlogEventItemCont-tit['"]>([\s\S]*?)<\/h4>/)?.[1] ?? "");
    const period = parsePeriod(block.match(/BlogEventItemCont-date['"]>([^<]*)</)?.[1] ?? "");
    if (!url.startsWith(`${COEX}/exhibitions/`) || !title || !period) continue;
    out.push({
      venue: "coex",
      sourceId: sha(url),
      url,
      title,
      ...period,
      hall: nonEmpty(plain(block.match(/BlogEventItemCont-hall['"]>([^<]*)</)?.[1] ?? "")),
      kind: nonEmpty(plain(block.match(/BlogEventItemCont-cate[^>]*>([^<]*)</)?.[1] ?? "")),
      imageUrl: absolute(COEX, imgSrc(block)),
    });
  }
  return out;
}

export function parseCoexDetail(raw: string): FairDetail {
  const html = stripComments(raw);
  const body: Record<string, string> = {};
  for (const [, label, value] of html.matchAll(
    /EventDetailBoxBodyTitle['"]>([^<]*)<\/div>\s*<div class=['"]EventDetailBoxBodyText['"][^>]*>([\s\S]*?)<\/div>/g,
  )) {
    body[plain(label)] = plain(value);
  }

  const timeStart = html.indexOf("관람 시간");
  const timeEnd = html.indexOf("관람 장소", timeStart);
  const timeHtml = timeStart >= 0 ? html.slice(timeStart, timeEnd > timeStart ? timeEnd : undefined) : "";
  const hours = [...timeHtml.matchAll(/<dl class=['"]EventTimeItem['"]>([\s\S]*?)<\/dl>/g)]
    .map(([, dl]) => plain(dl))
    .filter(Boolean)
    .join(" / ");

  const homepage = html.match(/<a href=["']([^"']*)["'][^>]*class=["'][^"']*EventDetailThumbLink-link url["']/)?.[1];
  return {
    hours: nonEmpty(hours),
    fee: nonEmpty(body["입장료"]),
    organizer: nonEmpty(body["주최"]),
    homepage: normalizeHomepage(homepage ? decodeEntities(homepage) : undefined),
  };
}

// ── 세텍 ──────────────────────────────────────────────

export const setecListUrl = (page: number) => `${SETEC}/front/schedule/list.do?pageIndex=${page}`;
export const setecViewUrl = (id: string) => `${SETEC}/front/schedule/view.do?sIdx=${id}`;

export function parseSetecList(html: string): FairListing[] {
  const out: FairListing[] = [];
  for (const [, id, block] of html.matchAll(/fn_view\('(\d+)'\)[^>]*>([\s\S]*?)<\/a>/g)) {
    const title = plain(block.match(/<strong>([\s\S]*?)<\/strong>/)?.[1] ?? "");
    const period = parsePeriod(block.match(/기간\s*:\s*([^<]*)</)?.[1] ?? "");
    if (!title || !period) continue;
    out.push({
      venue: "setec",
      sourceId: id,
      url: setecViewUrl(id),
      title,
      ...period,
      hall: nonEmpty(plain(block.match(/장소\s*:\s*([^<]*)</)?.[1] ?? "")),
      imageUrl: absolute(SETEC, imgSrc(block)),
    });
  }
  return out;
}

export function parseSetecDetail(raw: string): FairDetail {
  const html = stripComments(raw);
  const rows: Record<string, string> = {};
  for (const [, label, value] of html.matchAll(/<strong class="tit">([^<]*)<\/strong>\s*<p>([\s\S]*?)<\/p>/g)) {
    rows[plain(label)] = plain(value);
  }
  const fee = nonEmpty(rows["입장료"]);
  return {
    hours: nonEmpty(rows["시간"]),
    fee: fee === "미정" ? undefined : fee,
    organizer: nonEmpty(rows["주최"]),
    homepage: normalizeHomepage(rows["홈페이지"]),
  };
}

// ── 킨텍스 ─────────────────────────────────────────────

export function kintexListUrl(page: number, from: string, to: string): string {
  const q = new URLSearchParams({
    pageIndex: String(page),
    pageUnit: "30",
    searchKeyword: "",
    searchType: "",
    searchStartDt: from,
    searchEndDt: to,
  });
  return `${KINTEX}/web/ko/event/list.do?${q}`;
}
export const kintexViewUrl = (seq: string) => `${KINTEX}/web/ko/event/view.do?seq=${seq}`;

export function parseKintexList(html: string): FairListing[] {
  const out: FairListing[] = [];
  for (const [, seq, block] of html.matchAll(/fnView\('\.\/view\.do',\s*'?(\d+)'?\);?["'][^>]*>([\s\S]*?)<\/a>/g)) {
    const title = plain(block.match(/item-subject">([\s\S]*?)<\/div>/)?.[1] ?? "");
    const period = parsePeriod(block.match(/item-date">([^<]*)</)?.[1] ?? "");
    if (!title || !period) continue;
    const src = imgSrc(stripComments(block));
    out.push({
      venue: "kintex",
      sourceId: seq,
      url: kintexViewUrl(seq),
      title,
      ...period,
      hall: nonEmpty(plain(block.match(/item-client">([\s\S]*?)<\/div>/)?.[1] ?? "").replace(/\s*,\s*/g, ", ")),
      kind: nonEmpty(plain(block.match(/event-label-ko">([^<]*)</)?.[1] ?? "")),
      imageUrl: src && !src.includes("/images/tmp/") ? absolute(KINTEX, src) : undefined,
    });
  }
  return out;
}

export function parseKintexDetail(raw: string): FairDetail {
  const html = stripComments(raw);
  const info: Record<string, string> = {};
  // 위쪽 요약 ("기 간", "관 람 시 간"처럼 글자 사이에 공백이 있음)
  for (const [, label, value] of html.matchAll(/<div class="title">([^<]*)<\/div>\s*<div class="info">([\s\S]*?)<\/div>/g)) {
    info[plain(label).replace(/\s/g, "")] = plain(value);
  }
  // 아래쪽 표 (홈페이지는 링크)
  let homepage: string | undefined;
  for (const [, label, value] of html.matchAll(/<th scope="row">([^<]*)<\/th>\s*<td[^>]*>([\s\S]*?)<\/td>/g)) {
    if (plain(label) === "홈페이지") homepage = value.match(/href="([^"]+)"/)?.[1] ?? plain(value);
  }
  return {
    hours: nonEmpty(info["관람시간"]),
    fee: nonEmpty(info["입장료"]),
    organizer: nonEmpty(info["주최"]),
    homepage: normalizeHomepage(homepage ? decodeEntities(homepage) : undefined),
  };
}

// ── 소비자용 판단 단서 ─────────────────────────────────────

/**
 * 제목·분류에서 찾은 단어로 매기는 첫 판단. 운영자가 목록에서 최종 판단합니다 (ADM-11).
 * 2026-12-16 세 전시장 실제 일정(약 90건)으로 맞춤. 오판해도 "확인 필요"로 가도록 양쪽 단어가 섞이면 unsure.
 * 단어 일부만 맞는 경우를 조심: "제조"는 "국제조각"에, "청소"는 "청소년"에 걸려서 "전자제조"·"청소위생"으로 씀.
 */
const CONSUMER_WORDS = [
  "페어", "fair", "페스타", "festa", "페스티벌", "festival", "축제", "일러스트", "핸드메이드", "공예", "크래프트",
  "리빙", "데코", "인테리어", "가구", "웨딩", "혼수", "베이비", "맘스", "육아", "유아", "키즈", "펫", "반려", "캣",
  "커피", "카페", "맥주", "와인", "위스키", "드링크", "푸드", "디저트", "베이커리", "비건", "캠핑", "골프", "낚시",
  "레저", "아트", "미술", "조각", "조형", "굿즈", "캐릭터", "게임", "코믹", "만화", "웹툰", "애니", "문구", "뷰티",
  "패션", "주얼리", "카메라", "여행", "선물", "파충류", "공룡", "곤충", "뮤직", "음악", "클래식", "공연", "영화",
  "콘서트", "머니쇼", "재테크", "정원", "가드닝", "플라워", "건강",
];
const TRADE_WORDS = [
  "산업", "기술", "테크", "소재", "부품", "장비", "기계", "설비", "자동화", "반도체", "세미콘", "배터리", "에너지",
  "전력", "그리드", "일렉", "환경", "물류", "유통", "공급망", "전자제조", "의료기기", "병원", "바이오", "제약", "방송",
  "조명", "보안", "시큐", "건설", "건축", "툴&", "세이프티", "청소위생", "건물관리", "주택관리", "수출", "수입",
  "이커머스", "소공인", "인공지능", "빅데이터", "로보", "컨벤션", "포럼", "세미나", "교육박람회",
];
/** 하나라도 있으면 다른 단어와 상관없이 대상 아님 (교육·창업·업계 행사) */
const NOT_TARGET_WORDS = [
  "유학", "이민", "편입", "입시", "입주", "호텔페어", "설명회", "학회", "보수교육", "개원", "채용", "프랜차이즈",
  "창업", "컨퍼런스", "바이어", "b2b", "수출상담",
];
/** 전시장 분류 중 일반 관람객 행사 */
const CONSUMER_KINDS = ["문화행사", "Pop-up/Event"];
/** 전시장 분류 중 회의·학회 */
const TRADE_KINDS = ["회의", "Convention"];

export type AudienceHint = { audience: FairAudience; hints: string[] };

export function audienceHint(title: string, kind?: string): AudienceHint {
  const t = title.toLowerCase();
  const plus = CONSUMER_WORDS.filter((w) => t.includes(w));
  if (kind && CONSUMER_KINDS.includes(kind)) plus.push(kind);
  const minus = TRADE_WORDS.filter((w) => t.includes(w));
  if (kind && TRADE_KINDS.includes(kind)) minus.push(kind);
  const block = NOT_TARGET_WORDS.filter((w) => t.includes(w));
  const hints = [...plus.map((w) => `+${w}`), ...[...block, ...minus].map((w) => `-${w}`)];
  if (block.length > 0) return { audience: "trade", hints };
  if (plus.length > 0 && minus.length === 0) return { audience: "consumer", hints };
  if (minus.length > 0 && plus.length === 0) return { audience: "trade", hints };
  return { audience: "unsure", hints };
}
