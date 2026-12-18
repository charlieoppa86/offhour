/**
 * EXT-01 서울시 문화행사 정보 (서울 열린데이터광장 `culturalEventInfo`).
 * 응답 → 행사 필드로 바꾸는 순수 함수들. Firestore 없이 테스트합니다.
 *
 * 응답에는 주소 칸이 없고 장소 이름(PLACE)·구(GUNAME)·좌표(LAT/LOT)가 옵니다.
 * 원본 ID도 따로 없어서 문화포털 링크(HMPG_ADDR)의 cultcode를 sourceId로 씁니다.
 */

import { decodeEntities } from "../lib/html";

export const SEOUL_CATEGORY = "전시/미술";
const PAGE_SIZE = 1000; // API 한 번 최대 건수
const TIMEOUT_MS = 20_000;

export type SeoulRow = {
  CODENAME?: string;
  GUNAME?: string;
  TITLE?: string;
  DATE?: string;
  PLACE?: string;
  ORG_NAME?: string;
  ORG_LINK?: string;
  MAIN_IMG?: string;
  STRTDATE?: string;
  END_DATE?: string;
  LAT?: string;
  LOT?: string;
  HMPG_ADDR?: string;
  PRO_TIME?: string;
  /** "무료" / "유료" */
  IS_FREE?: string;
};

export type Source = "seoul_api" | "culture_api";

/** 행사로 쓸 수 있게 정리한 값 (지역·주소는 아직 모름) */
export type Exhibition = {
  source: Source;
  sourceId: string;
  title: string;
  brand?: string;
  startDate: string;
  endDate: string;
  openingHours?: string;
  /** 입장료 (원본이 알려 줄 때만, 2026-12-18) */
  admission?: "free" | "paid";
  imageUrl?: string;
  officialUrl?: string;
  gu: string;
  place: string;
  /** 원본이 주는 공연장 주소 (EXT-02 상세). 카카오를 못 쓸 때 화면 주소로 씀 */
  placeAddr?: string;
  point?: { lat: number; lng: number };
};

export type SkipReason = "no-id" | "bad-date" | "ended" | "no-title";

type FetchFn = (url: string, init: { signal: AbortSignal }) => Promise<{ ok: boolean; status: number; text(): Promise<string> }>;

type SeoulBody = {
  culturalEventInfo?: { list_total_count?: number; RESULT?: { CODE?: string; MESSAGE?: string }; row?: SeoulRow[] };
  RESULT?: { CODE?: string; MESSAGE?: string };
};

/** 오류일 때는 json을 요청해도 XML(<RESULT><CODE>…)로 올 때가 있어 둘 다 읽습니다. */
function parseBody(raw: string): SeoulBody {
  try {
    return JSON.parse(raw) as SeoulBody;
  } catch {
    const code = raw.match(/<CODE>([^<]*)<\/CODE>/)?.[1];
    const message = raw.match(/<MESSAGE>(?:<!\[CDATA\[)?([^<\]]*)/)?.[1]?.trim();
    return { RESULT: { CODE: code ?? "PARSE-ERROR", MESSAGE: message ?? raw.slice(0, 100) } };
  }
}

/** 전시/미술 분류만 모두 받아 옵니다 (1,000건씩 끝까지). */
export async function fetchSeoulExhibitions(key: string, fetchFn: FetchFn = fetch): Promise<SeoulRow[]> {
  const rows: SeoulRow[] = [];
  for (let start = 1; ; start += PAGE_SIZE) {
    const end = start + PAGE_SIZE - 1;
    const url =
      `http://openapi.seoul.go.kr:8088/${encodeURIComponent(key)}/json/culturalEventInfo/` +
      `${start}/${end}/${encodeURIComponent(SEOUL_CATEGORY)}`;
    const res = await fetchFn(url, { signal: AbortSignal.timeout(TIMEOUT_MS) });
    if (!res.ok) throw new Error(`서울시 API 응답 ${res.status}`);
    const body = parseBody(await res.text());
    const data = body.culturalEventInfo;
    const result = data?.RESULT ?? body.RESULT;
    if (result?.CODE === "INFO-200") break; // 데이터 없음
    if (result?.CODE !== "INFO-000") throw new Error(`서울시 API ${result?.CODE ?? "?"}: ${result?.MESSAGE ?? ""}`);
    rows.push(...(data?.row ?? []));
    if (end >= (data?.list_total_count ?? 0)) break;
  }
  return rows;
}

const ymd = (s?: string) => {
  const m = s?.trim().match(/^(\d{4}-\d{2}-\d{2})/);
  return m ? m[1] : null;
};

/** 공백 정리 + HTML 엔티티 풀기 (원본에 "&ldquo;" 등이 섞여 옴) */
export const text = (s?: string) => {
  const t = (s === undefined ? s : decodeEntities(s))?.replace(/\s+/g, " ").trim();
  return t ? t : undefined;
};

export const httpUrl = (s?: string) => {
  const t = s?.trim();
  return t && /^https?:\/\//.test(t) ? t : undefined;
};

/** db.md 2-1: 행사명 최대 80자 */
export function clampTitle(title: string): string {
  const chars = Array.from(title);
  return chars.length <= 80 ? title : chars.slice(0, 79).join("") + "…";
}

export function cultcode(hmpgAddr?: string): string | null {
  const m = hmpgAddr?.match(/[?&]cultcode=(\d+)/);
  return m ? m[1] : null;
}

/** 좌표가 서울 근처일 때만 (원본에 0이나 뒤바뀐 값이 섞일 수 있음) */
export function seoulPoint(lat?: string, lng?: string): { lat: number; lng: number } | undefined {
  let a = Number(lat);
  let b = Number(lng);
  if (a > 100 && b < 100) [a, b] = [b, a];
  return a > 37.4 && a < 37.72 && b > 126.7 && b < 127.25 ? { lat: a, lng: b } : undefined;
}

/** 서울시 IS_FREE → 입장료. 모르는 값은 없음 */
export function admissionOf(isFree?: string): "free" | "paid" | undefined {
  const t = text(isFree);
  return t === "무료" ? "free" : t === "유료" ? "paid" : undefined;
}

/** 원본 한 줄 → 전시. 쓸 수 없으면 건너뛴 이유. today는 서울 기준 YYYY-MM-DD */
export function toExhibition(row: SeoulRow, today: string): Exhibition | SkipReason {
  const sourceId = cultcode(row.HMPG_ADDR);
  if (!sourceId) return "no-id";
  const title = text(row.TITLE);
  if (!title) return "no-title";

  const [dateStart, dateEnd] = (row.DATE ?? "").split("~");
  const startDate = ymd(row.STRTDATE) ?? ymd(dateStart);
  const endDate = ymd(row.END_DATE) ?? ymd(dateEnd);
  if (!startDate || !endDate || endDate < startDate) return "bad-date";
  if (endDate < today) return "ended";

  const brand = text(row.ORG_NAME);
  return {
    source: "seoul_api",
    sourceId,
    title: clampTitle(title),
    brand: brand && brand !== "기타" ? brand : undefined,
    startDate,
    endDate,
    openingHours: text(row.PRO_TIME),
    admission: admissionOf(row.IS_FREE),
    imageUrl: httpUrl(row.MAIN_IMG),
    officialUrl: httpUrl(row.ORG_LINK) ?? httpUrl(row.HMPG_ADDR),
    gu: text(row.GUNAME) ?? "",
    place: text(row.PLACE) ?? "",
    point: seoulPoint(row.LAT, row.LOT),
  };
}

/** 카카오로 주소를 못 얻었을 때 화면에 보일 주소. 원본 주소가 있으면 그것 + 장소 이름 */
export function fallbackAddress(ex: Pick<Exhibition, "gu" | "place" | "placeAddr">): string {
  const addr = ex.placeAddr?.replace(/^서울특별시\s*/, "서울 ");
  if (addr?.startsWith("서울 ")) return displayAddress(addr, ex.place);
  return ["서울", ex.gu, ex.place].filter(Boolean).join(" ");
}

/** 카카오 도로명 주소 + 장소 이름. "서울 서초구 남부순환로 2406 (예술의전당 한가람미술관)" */
export function displayAddress(road: string, place: string): string {
  return place && !road.includes(place) ? `${road} (${place})` : road;
}

/** 서울 기준 오늘 YYYY-MM-DD */
export function seoulToday(now: Date = new Date()): string {
  return now.toLocaleDateString("sv-SE", { timeZone: "Asia/Seoul" });
}
