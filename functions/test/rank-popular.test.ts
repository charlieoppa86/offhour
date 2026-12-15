import assert from "node:assert/strict";
import { test } from "node:test";
import { nextMonth, pickPopular, type CalendarItem } from "../src/jobs/rank-popular";

const item = (id: string, endDate: string, title = id): CalendarItem => ({
  id, title, category: "popup", region: "seongsu", startDate: "2026-12-01", endDate,
});

test("nextMonth: 12월 다음은 다음 해 1월", () => {
  assert.equal(nextMonth("2026-12"), "2027-01");
  assert.equal(nextMonth("2026-09"), "2026-10");
});

test("pickPopular: 찜 많은 순, 같으면 곧 끝나는 순 → 이름순", () => {
  const items = [item("a", "2026-12-31"), item("b", "2026-12-20"), item("c", "2026-12-25", "나"), item("d", "2026-12-25", "가")];
  const counts = new Map([["a", 5], ["b", 2], ["c", 2], ["d", 2]]);
  assert.deepEqual(pickPopular(items, counts, "2026-12-16").map((r) => r.id), ["a", "b", "d", "c"]);
});

test("pickPopular: 찜 0개·끝난 행사는 빼고, 두 달 묶음에 겹친 행사는 한 번만, 개수 제한", () => {
  const items = [item("ended", "2026-12-15"), item("zero", "2026-12-31"), item("x", "2027-01-10"), item("x", "2027-01-10")];
  const counts = new Map([["ended", 9], ["x", 3]]);
  const ranked = pickPopular(items, counts, "2026-12-16");
  assert.deepEqual(ranked.map((r) => [r.id, r.saves]), [["x", 3]]);
  assert.equal(ranked[0].imageUrl, "");

  const many = Array.from({ length: 15 }, (_, i) => item(`e${i}`, "2026-12-31"));
  const all = new Map(many.map((m, i) => [m.id, i + 1]));
  assert.equal(pickPopular(many, all, "2026-12-16").length, 10);
});
