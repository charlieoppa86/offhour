/**
 * EXT-02 한눈에보는문화정보 조회서비스 (한국문화정보원, 공공데이터포털 B553457).
 * 응답 → 행사 필드로 바꾸는 순수 함수들. Firestore 없이 테스트합니다.
 *
 * - 응답은 XML만 옵니다 (JSON 선택 없음). 오류는 두 모양: 서비스 헤더(resultCode)와
 *   포털 게이트웨이(<OpenAPI_ServiceResponse><cmmMsgHeader>…).
 * - 목록(realm2)에는 주소·링크가 없고 좌표(gpsX=경도, gpsY=위도)·구(sigungu)·장소명이 옵니다.
 *   주소(placeAddr)·관람 링크(url)·포스터(imgUrl)는 상세(detail2)에만 있습니다.
 * - 주소 경로는 `cultureinfo` (공식 가이드 문서의 `cultrueinfo`는 오타, 2026-12-14 확인)
 */
import { decodeEntities } from "../lib/html";
import { clampTitle, httpUrl, seoulPoint, text, type Exhibition, type SkipReason } from "./seoul-events";

export const CULTURE_BASE = "https://apis.data.go.kr/B553457/cultureinfo";
export const REALM_EXHIBITION = "D000";
const PAGE_SIZE = 100; // API 한 번 최대 건수 (3~100)
const MAX_PAGES = 50; // 안전장치: 5,000건
const TIMEOUT_MS = 20_000;

export type CultureItem = Record<string, string>;

export type CultureDetail = {
  placeAddr?: string;
  officialUrl?: string;
  imageUrl?: string;
};

type FetchFn = (url: string, init: { signal: AbortSignal }) => Promise<{ ok: boolean; status: number; text(): Promise<string> }>;

function decode(raw: string): string {
  const cdata = raw.match(/^\s*<!\[CDATA\[([\s\S]*?)\]\]>\s*$/);
  if (cdata) return cdata[1];
  return decodeEntities(raw);
}

/** <tag>값</tag> 하나 */
function tag(xml: string, name: string): string | undefined {
  const m = xml.match(new RegExp(`<${name}>([\\s\\S]*?)</${name}>`));
  return m ? decode(m[1]).trim() : undefined;
}

/** <item> 안의 단순 자식 태그들 → 객체 */
function itemFields(xml: string): CultureItem {
  const out: CultureItem = {};
  for (const m of xml.matchAll(/<(\w+)>([\s\S]*?)<\/\1>/g)) out[m[1]] = decode(m[2]).trim();
  return out;
}

export type CulturePage = { totalCount: number; items: CultureItem[] };

/** XML 응답 읽기. 오류 응답이면 throw */
export function parseCultureXml(raw: string): CulturePage {
  const gatewayCode = tag(raw, "returnReasonCode");
  if (gatewayCode !== undefined) {
    throw new Error(`문화정보 API ${gatewayCode}: ${tag(raw, "errMsg") ?? tag(raw, "returnAuthMsg") ?? ""}`);
  }
  // 가이드 문서에는 reseultCode(오타)로도 적혀 있어 둘 다 봅니다.
  const code = tag(raw, "resultCode") ?? tag(raw, "reseultCode");
  if (code === undefined || !/^0+$/.test(code)) {
    throw new Error(`문화정보 API ${code ?? "PARSE-ERROR"}: ${tag(raw, "resultMsg") ?? raw.slice(0, 100)}`);
  }
  const items = [...raw.matchAll(/<item>([\s\S]*?)<\/item>/g)].map((m) => itemFields(m[1]));
  return { totalCount: Number(tag(raw, "totalCount") ?? items.length) || 0, items };
}

/** 공공데이터포털 키는 Decoding 키를 받아 여기서 한 번만 인코딩합니다. */
function url(op: string, key: string, params: Record<string, string>): string {
  const q = new URLSearchParams(params).toString();
  return `${CULTURE_BASE}/${op}?serviceKey=${encodeURIComponent(key)}&${q}`;
}

/** 서울 전시(분야 D000)를 100건씩 끝까지 받아 옵니다. */
export async function fetchCultureExhibitions(key: string, fetchFn: FetchFn = fetch): Promise<CultureItem[]> {
  const items: CultureItem[] = [];
  for (let page = 1; page <= MAX_PAGES; page++) {
    const res = await fetchFn(
      url("realm2", key, { PageNo: String(page), numOfrows: String(PAGE_SIZE), realmCode: REALM_EXHIBITION, sido: "서울" }),
      { signal: AbortSignal.timeout(TIMEOUT_MS) },
    );
    const body = await res.text();
    // 게이트웨이 오류는 401·400 등과 함께 XML 본문이 와서 본문을 먼저 읽습니다.
    if (!res.ok && !body.includes("<")) throw new Error(`문화정보 API 응답 ${res.status}`);
    const { totalCount, items: pageItems } = parseCultureXml(body);
    items.push(...pageItems);
    if (pageItems.length < PAGE_SIZE || page * PAGE_SIZE >= totalCount) break;
  }
  return items;
}

/** 상세: 주소·관람 링크·포스터. 못 받으면 null */
export async function fetchCultureDetail(seq: string, key: string, fetchFn: FetchFn = fetch): Promise<CultureDetail | null> {
  const res = await fetchFn(url("detail2", key, { seq }), { signal: AbortSignal.timeout(TIMEOUT_MS) });
  const { items } = parseCultureXml(await res.text());
  const d = items[0];
  if (!d) return null;
  return { placeAddr: text(d.placeAddr), officialUrl: httpUrl(d.url), imageUrl: imageUrl(d.imgUrl) };
}

/** YYYYMMDD → YYYY-MM-DD */
const ymd = (s?: string) => {
  const m = s?.trim().match(/^(\d{4})[-.]?(\d{2})[-.]?(\d{2})/);
  return m ? `${m[1]}-${m[2]}-${m[3]}` : null;
};

/** 문화포털 이미지는 http로 오는 경우가 있어 https로 (앱 ATS) */
function imageUrl(s?: string): string | undefined {
  return httpUrl(s?.replace(/^http:\/\/(www\.)?culture\.go\.kr\//, "https://www.culture.go.kr/"));
}

/** "서울특별시 마포구" / "마포구" → "마포구" */
function guOf(sigungu?: string): string {
  const parts = text(sigungu)?.split(" ") ?? [];
  return parts.find((p) => /[구군]$/.test(p)) ?? "";
}

export type CultureSkip = SkipReason | "not-seoul" | "online";

/** 원본 값이 엔티티를 두 번 적어 보냄 ("&amp;lt;" → XML 해석 후에도 "&lt;", 2026-12-14 확인) */
const clean = (s?: string) => text(s === undefined ? s : decodeEntities(s));

/** 목록 한 건 → 전시. 쓸 수 없으면 건너뛴 이유. today는 서울 기준 YYYY-MM-DD */
export function toCultureExhibition(item: CultureItem, today: string): Exhibition | CultureSkip {
  const sourceId = item.seq?.trim();
  if (!sourceId || !/^\d+$/.test(sourceId)) return "no-id";
  const title = clean(item.title);
  if (!title) return "no-title";
  if (/온라인/.test(title)) return "online"; // 찾아갈 수 없는 온라인 전시

  const startDate = ymd(item.startDate);
  const endDate = ymd(item.endDate);
  if (!startDate || !endDate || endDate < startDate) return "bad-date";
  if (endDate < today) return "ended";
  if (item.area && !item.area.trim().startsWith("서울")) return "not-seoul";

  return {
    source: "culture_api",
    sourceId,
    title: clampTitle(title),
    startDate,
    endDate,
    imageUrl: imageUrl(item.thumbnail),
    gu: guOf(item.sigungu),
    place: clean(item.place) ?? "",
    point: seoulPoint(item.gpsY, item.gpsX),
  };
}

/** 상세 값 덧붙이기 (포스터가 있으면 썸네일 대신) */
export function withDetail(ex: Exhibition, d: CultureDetail | null): Exhibition {
  if (!d) return ex;
  const gu = ex.gu || guOf(d.placeAddr?.replace(/^서울(특별시)?\s*/, ""));
  return { ...ex, gu, placeAddr: d.placeAddr, officialUrl: d.officialUrl ?? ex.officialUrl, imageUrl: d.imageUrl ?? ex.imageUrl };
}
