import assert from "node:assert/strict";
import { test } from "node:test";
import { EVENT_GENRE_LABELS, EVENT_GENRES, eventGenres, validGenres } from "../../shared/event-genres";
import { eventInputSchema } from "../../shared/event-schema";

// 2026-12-26 측정에 쓴 실제 행사 제목
test("팝업: 단서가 나온 분류 모두, 긴 이름 속 짧은 단서는 버림", () => {
  assert.deepEqual(eventGenres("popup", "둘리와 친구들 다이어리"), ["entertainment", "living"]);
  assert.deepEqual(eventGenres("popup", "라인프렌즈 BT21 LOVE HOUSE"), ["entertainment"]); // "렌즈" 아님
  assert.deepEqual(eventGenres("popup", "안경만두 X 꺅두기 : 만두기 사우나"), ["entertainment"]); // "안경" 아님
  assert.deepEqual(eventGenres("popup", "폴로 랄프로렌 홀리데이 익스피리언스"), ["fashion_beauty"]);
  assert.deepEqual(eventGenres("popup", "<향기로운 꽃은 늠름하게 핀다>"), []); // "꽃"은 단서에서 뺌
  assert.deepEqual(eventGenres("popup", "몰든"), []);
});

test("전시: 제목 단서 먼저, 없으면 장소", () => {
  assert.deepEqual(eventGenres("exhibition", "조성호 개인전 “반풍경”", "서울 종로구 인사동길 41-1 (인사아트센터)"), ["art"]);
  assert.deepEqual(eventGenres("exhibition", "Anonymity", "서울 종로구 갤러리 그림손"), ["art"]);
  assert.deepEqual(eventGenres("exhibition", "대동여지도를 펼치다", "서울 용산구 서빙고로 137 국립중앙박물관"), ["history"]);
  // 국립중앙박물관이어도 제목이 미술이면 미술
  assert.deepEqual(eventGenres("exhibition", "모던 아트의 탄생 - 쿤스트하우스 취리히 소장품 특별전", "국립중앙박물관"), ["art"]);
  assert.deepEqual(eventGenres("exhibition", "에퀴녹스: 추분_춘분", "서울 종로구 서울공예박물관"), ["craft"]);
  assert.deepEqual(eventGenres("exhibition", "어린이박물관 새단장 <문화유산 속 마음>", "국립중앙박물관"), ["experience", "history"]);
  assert.deepEqual(eventGenres("exhibition", "미디어아트 특별전", ""), ["experience"]); // "아트"는 "미디어아트" 안이라 미술 아님
  assert.deepEqual(eventGenres("exhibition", "From Here to There", "서울 용산구"), []);
});

test("박람회: 여러 분류 가능, 업계·교육 행사는 분류 없음", () => {
  assert.deepEqual(eventGenres("fair", "서울일러스트레이션페어 V.22"), ["art"]);
  assert.deepEqual(eventGenres("fair", "2027 티&크래프트 페어"), ["living", "food"]);
  assert.deepEqual(eventGenres("fair", "제51회 베페 베이비페어"), ["family"]);
  assert.deepEqual(eventGenres("fair", "2027 대한민국 교육박람회"), []);
});

test("분류마다 관리자 이름이 있고, 종류에 없는 값은 버림", () => {
  for (const c of ["popup", "exhibition", "fair"] as const) {
    for (const g of EVENT_GENRES[c]) assert.ok((EVENT_GENRE_LABELS[c] as Record<string, string>)[g], `${c}.${g}`);
  }
  assert.deepEqual(validGenres("exhibition", ["fnb", "art", "history", 3]), ["art", "history"]);
});

test("입력 검사: genres는 종류에 맞는 것만 남기고, 없으면 빈 배열", () => {
  const base = {
    title: "t", brand: "", category: "fair", region: "samseong", startDate: "2027-01-01", endDate: "2027-01-02",
    openingHours: "", address: "서울 강남구 영동대로 513", imageUrl: "", officialUrl: "", sourceName: "코엑스",
  };
  const a = eventInputSchema.parse({ ...base, genres: ["food", "fnb"] });
  assert.deepEqual(a.genres, ["food"]);
  assert.deepEqual(eventInputSchema.parse(base).genres, []);
  const bad = eventInputSchema.safeParse({ ...base, endDate: "2026-12-31" });
  assert.equal(bad.success, false);
  assert.deepEqual(bad.error!.issues[0].path, ["endDate"]);
});
