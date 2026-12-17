import assert from "node:assert/strict";
import { test } from "node:test";
import { addDays, candidateFields, fairId, fairKey, listVenue, type FetchText } from "../src/jobs/collect-fair-candidates";
import type { FairListing } from "../src/jobs/fair-sources";

const setecItem = (id: string, title: string, period: string) =>
  `<a href="#" onclick="fn_view('${id}'); return false;"><strong>${title}</strong><ul><li>기간 : ${period}</li><li>장소 : 제1전시실</li></ul></a>`;

/** 주소 → 페이지 (없으면 빈 페이지). 부른 주소를 기록 */
function fakeFetch(pages: Record<string, string>): FetchText & { calls: string[] } {
  const calls: string[] = [];
  const fn = (async (url: string) => {
    calls.push(url);
    return pages[url] ?? "<html></html>";
  }) as FetchText & { calls: string[] };
  fn.calls = calls;
  return fn;
}

test("addDays: 달·해를 넘김", () => {
  assert.equal(addDays("2026-12-16", 180), "2027-06-14");
  assert.equal(addDays("2026-12-31", 1), "2027-01-01");
});

test("세텍: 새 항목이 없는 쪽에서 멈추고, 끝난 것·180일 넘는 것은 뺌", async () => {
  const base = "https://www.setec.or.kr/front/schedule/list.do?pageIndex=";
  const fetchText = fakeFetch({
    [`${base}1`]:
      setecItem("1", "어제 끝난 페어", "2026-12-10 ~ 2026-12-15") +
      setecItem("2", "오늘 끝나는 페어", "2026-12-12 ~ 2026-12-16"),
    [`${base}2`]: setecItem("3", "반년 뒤 페어", "2027-06-14 ~ 2027-06-16") + setecItem("4", "너무 먼 페어", "2027-06-15 ~ 2027-06-16"),
    // 마지막 다음 쪽이 같은 쪽을 다시 줘도 멈춤
    [`${base}3`]: setecItem("4", "너무 먼 페어", "2027-06-15 ~ 2027-06-16"),
  });
  const items = await listVenue("setec", fetchText, "2026-12-16");
  assert.deepEqual(
    items.map((i) => i.title),
    ["오늘 끝나는 페어", "반년 뒤 페어"],
  );
  assert.equal(fetchText.calls.length, 3);
});

test("코엑스: Exhibition·Pop-up/Event 두 분류를 읽고 같은 행사는 하나로", async () => {
  const item = (slug: string, title: string) => `
    <a href='https://www.coex.co.kr/exhibitions/${slug}/?var_page=1' class='BlogEventItem-link'>
      <p class='BlogEventItemCont-cate pink'>Exhibition</p><h4 class='BlogEventItemCont-tit'>${title}</h4>
      <div class='BlogEventItemCont-date'>2026.12.24 - 2026.12.27</div><div class='BlogEventItemCont-hall'>Hall C</div></a>`;
  const fetchText: FetchText = async (url) => {
    const u = new URL(url);
    if (u.searchParams.get("var_page") !== "1") return "";
    assert.equal(u.searchParams.get("search_start_date"), "2026.12.16");
    assert.equal(u.searchParams.get("search_end_date"), "2027.06.14");
    return u.searchParams.get("search_type") === "8" ? item("a", "페어 A") + item("b", "페어 B") : item("b", "페어 B");
  };
  const items = await listVenue("coex", fetchText, "2026-12-16");
  assert.deepEqual(items.map((i) => i.title).sort(), ["페어 A", "페어 B"]);
});

test("candidateFields: 빈 값은 빼고, 분류를 붙임. 상세를 못 읽었으면 detail 없음", () => {
  const l: FairListing = {
    venue: "kintex",
    sourceId: "26080613",
    url: "https://www.kintex.com/web/ko/event/view.do?seq=26080613",
    title: "문구전 2026 겨울",
    startDate: "2026-12-19",
    endDate: "2026-12-20",
    kind: "문화행사",
    imageUrl: undefined,
  };
  assert.equal(fairId(l), "kintex_26080613");
  const withDetail = candidateFields(l, { hours: "12:00~17:00", fee: undefined });
  assert.deepEqual(withDetail.detail, { hours: "12:00~17:00" });
  assert.equal(withDetail.audience, "b2c");
  assert.deepEqual(withDetail.hints, ["+문구", "+문화행사"]);
  assert.equal("imageUrl" in withDetail, false);
  assert.equal("hall" in withDetail, false);
  assert.equal("detail" in candidateFields(l, undefined), false);
});

test("fairKey: 띄어쓰기·기호·대소문자가 달라도 같은 행사, 시작일·전시장이 다르면 다른 행사", () => {
  const a = fairKey({ venue: "coex", startDate: "2027-01-08", title: "2027 서울 국제 핸드메이드페어 (봄)" });
  assert.equal(a, fairKey({ venue: "coex", startDate: "2027-01-08", title: "2027서울국제핸드메이드페어[봄]" }));
  assert.equal(fairKey({ venue: "coex", startDate: "2027-01-08", title: "K-Food Fair" }), fairKey({ venue: "coex", startDate: "2027-01-08", title: "k food fair" }));
  assert.notEqual(a, fairKey({ venue: "coex", startDate: "2027-05-08", title: "2027 서울 국제 핸드메이드페어 (봄)" }));
  assert.notEqual(a, fairKey({ venue: "setec", startDate: "2027-01-08", title: "2027 서울 국제 핸드메이드페어 (봄)" }));
});
