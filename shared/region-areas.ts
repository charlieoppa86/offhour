import areasData from "./region-areas.json";

/** 주소의 행정구역 (카카오 로컬 API 결과에서 뽑은 값) */
export type Area = {
  /** 시·도. "서울" 또는 "서울특별시" */
  sido: string;
  /** 구. "성동구" */
  gu: string;
  /** 법정동. "성수동1가" */
  legalDong?: string;
  /** 행정동. "성수1가1동" */
  adminDong?: string;
};

type Rule = { gu: string; dong?: string[]; region: string };

export const AREA_RULES: readonly Rule[] = areasData.rules;

/**
 * 구·동으로 11개 지역 코드를 정합니다 (region-areas.json, db.md 7절).
 * 서울이 아니거나 어떤 규칙에도 맞지 않으면 null (11개 지역 밖).
 * 법정동·행정동 중 하나라도 규칙의 앞부분과 맞으면 그 규칙을 씁니다.
 */
export function regionFromArea(area: Area): string | null {
  if (!area.sido.startsWith("서울")) return null;
  const dongs = [area.legalDong, area.adminDong].filter((d): d is string => !!d);
  for (const rule of AREA_RULES) {
    if (rule.gu !== area.gu) continue;
    if (!rule.dong) return rule.region;
    if (dongs.some((d) => rule.dong!.some((prefix) => d.startsWith(prefix)))) return rule.region;
  }
  return null;
}

/**
 * 동을 모를 때(카카오 좌표 변환 실패 등) 구만으로 정할 수 있는 지역.
 * 그 구의 규칙이 "구 전체" 하나뿐일 때만 돌려줍니다 (용산·송파·종로). 나머지는 null.
 */
export function regionFromGuOnly(sido: string, gu: string): string | null {
  if (!sido.startsWith("서울")) return null;
  const rules = AREA_RULES.filter((r) => r.gu === gu);
  return rules.length === 1 && !rules[0].dong ? rules[0].region : null;
}
