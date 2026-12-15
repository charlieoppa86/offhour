import data from "@shared/regions.json";

export type Region = { code: string; name: string };

/** 지역 11개 (db.md 7절). 원본은 저장소 루트 shared/regions.json */
export const REGIONS: readonly Region[] = data.regions;
export const REGION_CODES = REGIONS.map((r) => r.code) as [string, ...string[]];

export const CATEGORIES = [
  { code: "exhibition", name: "전시" },
  { code: "popup", name: "팝업" },
  { code: "fair", name: "박람회" },
] as const;
