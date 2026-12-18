import assert from "node:assert/strict";
import { test } from "node:test";
import { emptyEventForm, eventInputSchema } from "../../shared/event-schema";

const base = {
  ...emptyEventForm,
  title: "오프아워 팝업",
  region: "seongsu",
  startDate: "2026-12-18",
  endDate: "2026-12-31",
  address: "서울 성동구 연무장길 1",
  sourceName: "언론 보도",
};

test("입장 방식·입장료: 비우면 없음, 정해진 값만", () => {
  const empty = eventInputSchema.parse(base);
  assert.equal(empty.entry, undefined);
  assert.equal(empty.admission, undefined);
  const set = eventInputSchema.parse({ ...base, entry: "reservation", admission: "free" });
  assert.equal(set.entry, "reservation");
  assert.equal(set.admission, "free");
  assert.equal(eventInputSchema.safeParse({ ...base, entry: "maybe" }).success, false);
  assert.equal(eventInputSchema.safeParse({ ...base, admission: "cheap" }).success, false);
  // 예전 관리자 웹처럼 칸이 아예 없어도 됨
  const { entry: _e, admission: _a, ...old } = base;
  assert.equal(eventInputSchema.safeParse(old).success, true);
});
