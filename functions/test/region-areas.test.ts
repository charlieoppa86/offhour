import assert from "node:assert/strict";
import { test } from "node:test";
import regionsData from "../../shared/regions.json";
import { AREA_RULES, regionFromArea, type Area } from "../../shared/region-areas";

const seoul = (gu: string, legalDong?: string, adminDong?: string): Area => ({ sido: "서울특별시", gu, legalDong, adminDong });

test("규칙의 지역 코드는 모두 regions.json에 있고, 모든 지역에 규칙이 하나 이상 있음", () => {
  const codes = regionsData.regions.map((r) => r.code);
  for (const rule of AREA_RULES) assert.ok(codes.includes(rule.region), rule.region);
  for (const code of codes) assert.ok(AREA_RULES.some((r) => r.region === code), code);
});

const cases: [string, Area, string | null][] = [
  ["성수 법정동", seoul("성동구", "성수동2가", "성수2가3동"), "seongsu"],
  ["성수 밖 성동구", seoul("성동구", "왕십리동", "왕십리도선동"), null],
  ["홍대 서교동", seoul("마포구", "서교동", "서교동"), "hongdae"],
  ["연남동은 홍대", seoul("마포구", "연남동", "연남동"), "hongdae"],
  ["망원 행정동", seoul("마포구", "망원동", "망원1동"), "hapjeong"],
  ["상수동(행정동 서강동)은 홍대", seoul("마포구", "상수동", "서강동"), "hongdae"],
  ["상암동은 밖", seoul("마포구", "상암동", "상암동"), null],
  ["더현대 서울 여의도동", seoul("영등포구", "여의도동", "여의동"), "yeouido"],
  ["영등포동은 밖", seoul("영등포구", "영등포동4가", "영등포동"), null],
  ["가로수길 신사동", seoul("강남구", "신사동", "신사동"), "sinsa"],
  ["도산공원: 법정동 신사동 + 행정동 압구정동 → 압구정", seoul("강남구", "신사동", "압구정동"), "apgujeong"],
  ["청담은 압구정", seoul("강남구", "청담동", "청담동"), "apgujeong"],
  ["코엑스 삼성동", seoul("강남구", "삼성동", "삼성1동"), "samseong"],
  ["역삼동은 강남", seoul("강남구", "역삼동", "역삼1동"), "gangnam"],
  ["예술의전당 서초동", seoul("서초구", "서초동", "서초3동"), "gangnam"],
  ["방배동은 밖", seoul("서초구", "방배동", "방배1동"), null],
  ["용산구 전체", seoul("용산구", "용산동6가", "서빙고동"), "yongsan"],
  ["잠실 송파", seoul("송파구", "신천동", "잠실6동"), "songpa"],
  ["종로구 전체", seoul("종로구", "삼청동", "삼청동"), "jongno"],
  ["DDP 을지로7가", seoul("중구", "을지로7가", "광희동"), "euljiro"],
  ["신당동은 밖", seoul("중구", "신당동", "신당동"), null],
  ["서울 밖 중구", { sido: "대구광역시", gu: "중구", legalDong: "동성로2가" }, null],
  ["시도 짧은 이름", { sido: "서울", gu: "성동구", legalDong: "성수동1가" }, "seongsu"],
];

for (const [name, area, expected] of cases) {
  test(`regionFromArea: ${name}`, () => assert.equal(regionFromArea(area), expected));
}
