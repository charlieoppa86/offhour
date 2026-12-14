/**
 * EXT-03 네이버 검색 API (NAVER Cloud API HUB, 2026-06 이관).
 * developers.naver.com의 예전 키는 쓸 수 없고, API HUB Application의 Client ID/Secret을 씁니다.
 * 확인됨(2026-12-14): 블로그·뉴스 모두 200, display 최대 100, sort=date.
 */

import { decodeEntities } from "./html";

export const NAVER_BASE = "https://naverapihub.apigw.ntruss.com/search/v1";
const TIMEOUT_MS = 10_000;

export type NaverKind = "blog" | "news";
export type NaverKeys = { id: string; secret: string };

/**
 * 후보로 쓸 값만: 제목·링크·게시일 + 요약(snippet).
 * 요약은 기간·주소·운영 시간을 뽑는 데만 쓰고 **저장하지 않습니다** (popup-facts.ts). 작성자는 받지 않음 — blueprint 6-3
 */
export type SearchHit = { title: string; url: string; postedAt?: string; snippet?: string };

type FetchFn = (
  url: string,
  init: { headers: Record<string, string>; signal: AbortSignal },
) => Promise<{ ok: boolean; status: number; text(): Promise<string> }>;

type RawItem = { title?: string; link?: string; originallink?: string; description?: string; postdate?: string; pubDate?: string };

/** 검색어 강조 <b>와 HTML 엔티티 제거 */
export function plainText(s: string): string {
  return decodeEntities(s.replace(/<[^>]+>/g, ""))
    .replace(/\s+/g, " ")
    .trim();
}

/** 블로그 postdate "20261214" / 뉴스 pubDate "Mon, 14 Dec 2026 07:02:00 +0900" → 서울 기준 YYYY-MM-DD */
export function postedDate(item: RawItem): string | undefined {
  const d = item.postdate?.match(/^(\d{4})(\d{2})(\d{2})$/);
  if (d) return `${d[1]}-${d[2]}-${d[3]}`;
  if (item.pubDate) {
    const t = new Date(item.pubDate);
    if (!Number.isNaN(t.getTime())) return t.toLocaleDateString("sv-SE", { timeZone: "Asia/Seoul" });
  }
  return undefined;
}

export function toHit(item: RawItem, kind: NaverKind): SearchHit | null {
  // 뉴스는 언론사 원문(originallink)이 있으면 그쪽
  const url = (kind === "news" ? item.originallink || item.link : item.link)?.trim();
  const title = plainText(item.title ?? "");
  if (!url || !/^https?:\/\//.test(url) || !title) return null;
  const snippet = plainText(item.description ?? "");
  return { title, url, postedAt: postedDate(item), ...(snippet ? { snippet } : {}) };
}

/** 한 페이지 (start 1~1000, display 1~100) */
export async function searchNaver(
  kind: NaverKind,
  query: string,
  keys: NaverKeys,
  opts: { start?: number; display?: number } = {},
  fetchFn: FetchFn = fetch,
): Promise<SearchHit[]> {
  const params = new URLSearchParams({
    query,
    display: String(opts.display ?? 100),
    start: String(opts.start ?? 1),
    sort: "date",
  });
  const res = await fetchFn(`${NAVER_BASE}/${kind}?${params}`, {
    headers: { "X-NCP-APIGW-API-KEY-ID": keys.id, "X-NCP-APIGW-API-KEY": keys.secret },
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  const body = await res.text();
  if (!res.ok) throw new Error(`네이버 검색 ${kind} ${res.status}: ${body.slice(0, 120)}`);
  const items = (JSON.parse(body) as { items?: RawItem[] }).items ?? [];
  return items.map((i) => toHit(i, kind)).filter((h): h is SearchHit => h !== null);
}

type RawImage = { link?: string; thumbnail?: string; sizewidth?: string; sizeheight?: string };

/**
 * 이미지 검색 (API HUB Application에서 "검색 > 이미지"를 켜야 함. 꺼져 있으면 401).
 * 원본 주소(link)만, 너무 작은 이미지(가로·세로 200 미만)는 뺌. 정확도순.
 */
export async function searchNaverImages(query: string, keys: NaverKeys, fetchFn: FetchFn = fetch): Promise<string[]> {
  const params = new URLSearchParams({ query, display: "10", sort: "sim", filter: "large" });
  const res = await fetchFn(`${NAVER_BASE}/image?${params}`, {
    headers: { "X-NCP-APIGW-API-KEY-ID": keys.id, "X-NCP-APIGW-API-KEY": keys.secret },
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  const body = await res.text();
  if (!res.ok) throw new Error(`네이버 이미지 검색 ${res.status}: ${body.slice(0, 120)}`);
  const items = (JSON.parse(body) as { items?: RawImage[] }).items ?? [];
  return items
    .filter((i) => Number(i.sizewidth ?? 0) >= 200 && Number(i.sizeheight ?? 0) >= 200)
    .map((i) => i.link?.trim() ?? "")
    .filter((u) => /^https?:\/\//.test(u));
}
