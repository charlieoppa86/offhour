import type { Area } from "../../../shared/region-areas";

/**
 * EXT-04 카카오 로컬 API: 주소 → 좌표·행정구역 (api.md 6절).
 * ADM-01(관리자 등록)과 FN-01(전시 수집)이 함께 씁니다.
 *
 * 순서: ① 주소 검색 → ② 못 찾으면 층·호수를 뗀 주소로 다시 → ③ 그래도 없으면 키워드(장소) 검색
 *       → 찾은 좌표로 행정구역(법정동·행정동) 조회.
 */

const BASE = "https://dapi.kakao.com/v2/local";
const TIMEOUT_MS = 5000;

export type FetchLike = FetchFn;
export type Geocoded = { lat: number; lng: number; area: Area };

type FetchFn = (url: string, init: { headers: Record<string, string>; signal: AbortSignal }) => Promise<{
  ok: boolean;
  status: number;
  json(): Promise<unknown>;
}>;

type Doc = Record<string, unknown>;

async function get(path: string, params: Record<string, string>, key: string, fetchFn: FetchFn): Promise<Doc[]> {
  const url = `${BASE}/${path}?${new URLSearchParams(params)}`;
  const res = await fetchFn(url, {
    headers: { Authorization: `KakaoAK ${key}` },
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  if (!res.ok) throw new Error(`카카오 로컬 API ${path} 응답 ${res.status}`);
  const body = (await res.json()) as { documents?: Doc[] };
  return body.documents ?? [];
}

function toPoint(doc: Doc | undefined): { lat: number; lng: number } | null {
  if (!doc) return null;
  const lat = Number(doc.y);
  const lng = Number(doc.x);
  return Number.isFinite(lat) && Number.isFinite(lng) ? { lat, lng } : null;
}

/** "서울 성동구 연무장길 20 2층 (성수동2가)" → "서울 성동구 연무장길 20". 줄일 게 없으면 null */
export function trimAddressDetail(address: string): string | null {
  const noParen = address.replace(/\([^)]*\)/g, " ").split(",")[0].replace(/\s+/g, " ").trim();
  const road = noParen.match(/^(.*?\S(?:로|길)\s*\d+(?:-\d+)?)(?=\s|$)/);
  const jibun = noParen.match(/^(.*?\S(?:동|가|리)\s*(?:산\s*)?\d+(?:-\d+)?)(?=\s|$)/);
  const trimmed = (road ?? jibun)?.[1]?.trim() ?? noParen;
  return trimmed !== address.trim() ? trimmed : null;
}

/** 주소 검색. 지역 이름만 맞은 결과(구 전체 등)는 좌표가 부정확해서 버립니다. */
async function searchAddress(query: string, key: string, fetchFn: FetchFn) {
  const docs = await get("search/address.json", { query, size: "1" }, key, fetchFn);
  const doc = docs.find((d) => d.address_type === "ROAD_ADDR" || d.address_type === "REGION_ADDR");
  return toPoint(doc);
}

async function searchKeyword(query: string, key: string, fetchFn: FetchFn) {
  const docs = await get("search/keyword.json", { query, size: "1" }, key, fetchFn);
  return toPoint(docs[0]);
}

/** 좌표 → 행정구역(법정동·행정동). FN-01은 공공 API가 준 좌표로 바로 부릅니다. */
export async function areaFromPoint(
  point: { lat: number; lng: number },
  key: string,
  fetchFn: FetchFn = fetch,
): Promise<Area | null> {
  const docs = await get(
    "geo/coord2regioncode.json",
    { x: String(point.lng), y: String(point.lat) },
    key,
    fetchFn,
  );
  const legal = docs.find((d) => d.region_type === "B");
  const admin = docs.find((d) => d.region_type === "H");
  const base = legal ?? admin;
  if (!base) return null;
  return {
    sido: String(base.region_1depth_name ?? ""),
    gu: String(base.region_2depth_name ?? ""),
    legalDong: legal ? String(legal.region_3depth_name ?? "") || undefined : undefined,
    adminDong: admin ? String(admin.region_3depth_name ?? "") || undefined : undefined,
  };
}

/** 좌표 → 도로명 주소 (없으면 지번 주소). 못 찾으면 null */
export async function addressFromPoint(
  point: { lat: number; lng: number },
  key: string,
  fetchFn: FetchFn = fetch,
): Promise<string | null> {
  const docs = await get("geo/coord2address.json", { x: String(point.lng), y: String(point.lat) }, key, fetchFn);
  const doc = docs[0] as { road_address?: { address_name?: string }; address?: { address_name?: string } } | undefined;
  return doc?.road_address?.address_name || doc?.address?.address_name || null;
}

/**
 * 주소를 좌표와 행정구역으로 바꿉니다. 찾지 못하면 null.
 * 네트워크·키 오류는 throw — 부르는 쪽에서 저장을 막지 않게 잡아서 처리합니다.
 */
export async function geocodeAddress(
  address: string,
  key: string,
  fetchFn: FetchFn = fetch,
): Promise<Geocoded | null> {
  const query = address.trim();
  if (!query) return null;

  let point = await searchAddress(query, key, fetchFn);
  const trimmed = point ? null : trimAddressDetail(query);
  if (!point && trimmed) point = await searchAddress(trimmed, key, fetchFn);
  if (!point) point = await searchKeyword(query, key, fetchFn);
  if (!point) return null;

  const area = await areaFromPoint(point, key, fetchFn);
  if (!area) return null;
  return { ...point, area };
}
