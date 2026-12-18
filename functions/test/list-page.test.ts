import assert from "node:assert/strict";
import { test } from "node:test";
import {
  nextMonth,
  renderHome,
  renderAppPage,
  renderListPage,
  renderSitemap,
  route,
  splitByStatus,
  upcomingItems,
  type ListItem,
} from "../src/web/list-page";
import { SITE } from "../src/web/share-page";

const it = (id: string, category: ListItem["category"], region: string, startDate: string, endDate: string): ListItem => ({
  id,
  title: `행사 ${id}`,
  category,
  region,
  startDate,
  endDate,
  imageUrl: "https://example.com/a.jpg",
});

const TODAY = "2026-12-18";
const ITEMS = [
  it("a", "popup", "seongsu", "2026-12-10", "2026-12-20"),
  it("b", "popup", "seongsu", "2026-12-01", "2026-12-31"),
  it("c", "popup", "seongsu", "2026-12-25", "2027-01-05"), // 곧 열림
  it("d", "popup", "yongsan", "2026-12-01", "2026-12-17"), // 어제 끝남
  it("e", "exhibition", "jongno", "2026-10-01", "2027-03-01"),
  it("f", "popup", "seongsu", "2027-03-01", "2027-03-10"), // 45일 넘게 남음
];

test("route: 첫 화면·사이트맵·종류·지역 목록, 모르는 지역·주소는 null", () => {
  assert.deepEqual(route("/"), { kind: "home" });
  assert.deepEqual(route("/sitemap.xml"), { kind: "sitemap" });
  assert.deepEqual(route("/app"), { kind: "app" });
  assert.deepEqual(route("/popup"), { kind: "list", category: "popup", region: undefined });
  assert.deepEqual(route("/fair/samseong/"), { kind: "list", category: "fair", region: "samseong" });
  assert.equal(route("/popup/busan"), null);
  assert.equal(route("/concert"), null);
});

test("nextMonth: 해를 넘김", () => {
  assert.equal(nextMonth("2026-12"), "2027-01");
  assert.equal(nextMonth("2027-01"), "2027-02");
});

test("upcomingItems: 끝난 것·45일 뒤 시작은 빼고, 두 달 묶음에 겹친 행사는 하나", () => {
  const got = upcomingItems([...ITEMS, ITEMS[1]], TODAY).map((i) => i.id).sort();
  assert.deepEqual(got, ["a", "b", "c", "e"]);
});

test("splitByStatus: 지금 열린 곳은 끝나는 날 순, 곧 열릴 곳은 시작일 순", () => {
  const { ongoing, soon } = splitByStatus(upcomingItems(ITEMS, TODAY).filter((i) => i.category === "popup"), TODAY);
  assert.deepEqual(ongoing.map((i) => i.id), ["a", "b"]);
  assert.deepEqual(soon.map((i) => i.id), ["c"]);
});

test("지역 목록 페이지: 검색어 제목·설명, 행사 링크, ItemList, 다른 지역 바로가기", () => {
  const all = upcomingItems(ITEMS, TODAY);
  const html = renderListPage(all, "popup", "seongsu", TODAY);
  assert.match(html, /<title>성수 팝업스토어 일정 · 지금 열린 곳 \(2026년 12월\) \| 오프아워<\/title>/);
  assert.match(html, /지금 열린 팝업스토어 2곳, 곧 열릴 1곳/);
  assert.ok(html.includes(`<link rel="canonical" href="${SITE.origin}/popup/seongsu">`));
  assert.ok(html.includes(`href="/e/a"`));
  assert.ok(html.includes(`"@type":"ItemList"`));
  assert.ok(!html.includes(`name="robots"`));
  assert.ok(!html.includes(`href="/e/d"`)); // 끝난 행사 없음
});

test("행사가 없는 목록은 noindex (얇은 페이지를 검색에 내지 않음)", () => {
  const html = renderListPage(upcomingItems(ITEMS, TODAY), "fair", "gangnam", TODAY);
  assert.ok(html.includes(`<meta name="robots" content="noindex">`));
  assert.match(html, /열린 박람회가 없어요/);
});

test("첫 화면: 종류별 곧 끝나는 곳과 지역 바로가기", () => {
  const html = renderHome(upcomingItems(ITEMS, TODAY), TODAY);
  assert.ok(html.includes(`href="/popup/seongsu"`));
  assert.ok(html.includes(`href="/exhibition/jongno"`));
  assert.ok(html.includes("서울 팝업스토어 전체 보기"));
});

test("사이트맵: 첫 화면, 행사가 있는 목록과 지역, 지금·곧 열리는 행사만", () => {
  const xml = renderSitemap(upcomingItems(ITEMS, TODAY), TODAY);
  assert.ok(xml.startsWith(`<?xml`));
  for (const path of ["/", "/popup", "/popup/seongsu", "/exhibition/jongno", "/e/a", "/e/c"]) {
    assert.ok(xml.includes(`<loc>${SITE.origin}${path}</loc>`), path);
  }
  assert.ok(!xml.includes(`${SITE.origin}/fair<`)); // 박람회 없음
  assert.ok(!xml.includes(`/popup/yongsan`)); // 용산은 끝난 행사뿐
  assert.ok(!xml.includes(`/e/d<`));
});

test("목록 페이지 설치 버튼은 /app?from=web, PC용 /app 페이지는 두 스토어 버튼(noindex)", () => {
  assert.ok(renderListPage(upcomingItems(ITEMS, TODAY), "popup", undefined, TODAY).includes(`href="/app?from=web"`));
  const html = renderAppPage("instagram");
  assert.ok(html.includes("App Store에서 받기") && html.includes("Google Play에서 받기"));
  assert.ok(html.includes("utm_source%3Dinstagram"));
  assert.ok(html.includes(`<meta name="robots" content="noindex">`));
});

test("첫 화면에만 검색엔진 소유 확인 태그", () => {
  const all = upcomingItems(ITEMS, TODAY);
  const home = renderHome(all, TODAY);
  if (SITE.verification.google) assert.ok(home.includes(`<meta name="google-site-verification" content="${SITE.verification.google}">`));
  if (SITE.verification.naver) assert.ok(home.includes(`<meta name="naver-site-verification" content="${SITE.verification.naver}">`));
  assert.ok(!renderListPage(all, "popup", undefined, TODAY).includes("site-verification"));
});
