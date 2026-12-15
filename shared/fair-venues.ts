/**
 * FN-05 박람회 후보를 모으는 전시장 (2026-12-16, db.md 2-15). Cloud Functions(수집)와 관리자 웹(등록 초안)이 함께 씁니다.
 *
 * - region: 앱 지역 코드. 킨텍스(고양)는 지금 지역 목록에 없어 null → 후보는 모으지만 등록하려면 지역을 먼저 추가해야 함
 * - address: 등록 초안의 주소. 관(Hall)은 괄호로 붙여, 좌표 변환(ADM-01)이 괄호를 떼고 도로명 주소로 찾게 합니다
 */
export const FAIR_VENUES = {
  coex: {
    name: "코엑스",
    region: "samseong",
    address: "서울 강남구 영동대로 513",
    sourceName: "코엑스 행사일정",
  },
  setec: {
    name: "세텍",
    region: "gangnam",
    address: "서울 강남구 남부순환로 3104",
    sourceName: "세텍 전시일정",
  },
  kintex: {
    name: "킨텍스",
    region: null,
    address: "경기 고양시 일산서구 킨텍스로 217-60",
    sourceName: "킨텍스 행사일정",
  },
} as const satisfies Record<string, { name: string; region: string | null; address: string; sourceName: string }>;

export type FairVenue = keyof typeof FAIR_VENUES;
export const FAIR_VENUE_CODES = Object.keys(FAIR_VENUES) as FairVenue[];

/** "서울 강남구 영동대로 513 (코엑스 Hall C)" */
export function fairAddress(venue: FairVenue, hall?: string | null): string {
  const v = FAIR_VENUES[venue];
  const place = [v.name, hall?.trim()].filter(Boolean).join(" ");
  return `${v.address} (${place})`;
}

/** 소비자용인지 판단 단서 (서버가 제목·분류로 매긴 값, 운영자가 최종 판단) */
export const FAIR_AUDIENCES = ["consumer", "unsure", "trade"] as const;
export type FairAudience = (typeof FAIR_AUDIENCES)[number];
