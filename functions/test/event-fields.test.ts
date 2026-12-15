import assert from "node:assert/strict";
import { test } from "node:test";
import { eventInputSchema } from "../../shared/event-schema";
import { saveRequestSchema } from "../src/admin/events";
import { monthsBetween, searchTokens } from "../src/lib/event-fields";

test("monthsBetween: 같은 달", () => {
  assert.deepEqual(monthsBetween("2026-12-01", "2026-12-20"), ["2026-12"]);
});

test("monthsBetween: 해를 넘김", () => {
  assert.deepEqual(monthsBetween("2026-11-28", "2027-01-03"), ["2026-11", "2026-12", "2027-01"]);
});

test("searchTokens: 문서 예시", () => {
  assert.deepEqual(searchTokens("성수 팝업"), ["성수", "수팝", "팝업"]);
});

test("searchTokens: 브랜드 포함, 소문자, 중복 제거", () => {
  assert.deepEqual(searchTokens("ABC 팝업", "abc"), ["ab", "bc", "c팝", "팝업"]);
});

const valid = {
  title: "테스트 팝업",
  brand: "",
  category: "popup",
  region: "seongsu",
  startDate: "2026-12-01",
  endDate: "2026-12-20",
  openingHours: "",
  address: "서울 성동구 연무장길 1",
  imageUrl: "",
  officialUrl: "https://example.com",
  sourceName: "공식 인스타그램",
};

test("스키마: 올바른 입력은 통과하고 빈 선택 값은 없앰", () => {
  const r = eventInputSchema.parse(valid);
  assert.equal(r.brand, undefined);
  assert.equal(r.officialUrl, "https://example.com");
});

test("스키마: 종료일이 시작일보다 앞이면 거부", () => {
  const r = eventInputSchema.safeParse({ ...valid, endDate: "2026-11-30" });
  assert.equal(r.success, false);
});

test("스키마: 11개 밖 지역 코드 거부", () => {
  assert.equal(eventInputSchema.safeParse({ ...valid, region: "busan" }).success, false);
});

test("saveRequestSchema: SDK가 보낸 null은 없음으로 (새 행사 eventId·빈 선택 칸)", () => {
  const req = saveRequestSchema.parse({
    eventId: null,
    event: {
      title: "메탈카드봇 팝업스토어", brand: null, category: "popup", region: "yongsan",
      startDate: "2026-12-10", endDate: "2026-12-31", openingHours: null, address: "서울 용산구 한강대로23길 55",
      imageUrl: null, officialUrl: null, sourceName: "언론 보도",
    },
  });
  assert.equal(req.eventId, undefined);
  const ev = eventInputSchema.parse(req.event);
  assert.equal(ev.brand, undefined);
  assert.equal(ev.imageUrl, undefined);
  assert.equal(saveRequestSchema.safeParse({ eventId: "abc", event: {} }).data?.eventId, "abc");
  assert.equal(saveRequestSchema.safeParse({ event: "x" }).success, false);
});

test("eventInputSchema: 종류는 전시·팝업·박람회(fair)만", () => {
  assert.equal(eventInputSchema.safeParse({ ...valid, category: "fair" }).success, true);
  assert.equal(eventInputSchema.safeParse({ ...valid, category: "festival" }).success, false);
});
