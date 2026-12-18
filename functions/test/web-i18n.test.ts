import assert from "node:assert/strict";
import { test } from "node:test";
import { renderHome, renderListPage, renderSitemap, upcomingItems, type ListItem } from "../src/web/list-page";
import { badge, renderEventPage, renderNotFound, SITE, type ShareEvent } from "../src/web/share-page";
import { alternateLinks, splitLang } from "../src/web/web-i18n";

const ev: ShareEvent = {
  id: "abc_123",
  title: "치이카와 팝업",
  category: "popup",
  region: "seongsu",
  startDate: "2026-12-01",
  endDate: "2026-12-20",
  address: "서울 성동구 연무장길 1",
  openingHours: "11:00~20:00",
  sourceName: "언론 보도",
  i18n: { en: { title: "Chiikawa Pop-up", openingHours: "11:00–20:00" }, ja: { title: "ちいかわポップアップ" } },
};

test("splitLang: 언어 앞부분과 나머지, 없으면 한국어", () => {
  assert.deepEqual(splitLang("/en/popup/seongsu"), { lang: "en", rest: "/popup/seongsu" });
  assert.deepEqual(splitLang("/zh-hant"), { lang: "zh-hant", rest: "/" });
  assert.deepEqual(splitLang("/ja/e/abc"), { lang: "ja", rest: "/e/abc" });
  assert.deepEqual(splitLang("/popup"), { lang: "ko", rest: "/popup" });
  assert.deepEqual(splitLang("/english"), { lang: "ko", rest: "/english" });
});

test("hreflang: 다섯 언어 + x-default(한국어), 첫 화면은 /en 처럼 끝 슬래시 없음", () => {
  const links = alternateLinks(SITE.origin, "/");
  assert.ok(links.includes(`hreflang="en" href="${SITE.origin}/en"`));
  assert.ok(links.includes(`hreflang="ko" href="${SITE.origin}/"`));
  assert.ok(links.includes(`hreflang="x-default" href="${SITE.origin}/"`));
  assert.ok(alternateLinks(SITE.origin, "/e/a").includes(`hreflang="zh-Hant" href="${SITE.origin}/zh-hant/e/a"`));
});

test("영어 행사 페이지: 번역 제목·운영 시간, 영어 문구, /en 주소, Google 지도 먼저", () => {
  const html = renderEventPage(ev, "2026-12-16", [], "en");
  assert.ok(html.includes(`<html lang="en">`));
  assert.ok(html.includes("<h1>Chiikawa Pop-up</h1>"));
  assert.ok(html.includes("<dd>11:00–20:00</dd>"));
  assert.ok(html.includes(`<link rel="canonical" href="${SITE.origin}/en/e/abc_123">`));
  assert.ok(html.includes(`href="/en/popup/seongsu">Seongsu</a>`));
  assert.ok(html.indexOf("Google Maps") < html.indexOf("Naver Map"));
  assert.ok(html.includes("Get the OFFHOUR app"));
  assert.ok(html.includes(`${SITE.legalBase}/en/privacy/`));
  assert.ok(!/[가-힣]{2,}/.test(html.replace(/서울 성동구 연무장길 1|언론 보도|치이카와 팝업/g, "")), "번역하지 않은 한국어 문구가 남음");
});

test("번역이 없는 언어는 원문 제목, 한국어 페이지는 그대로", () => {
  assert.ok(renderEventPage(ev, "2026-12-16", [], "zh-hans").includes("<h1>치이카와 팝업</h1>"));
  const ko = renderEventPage(ev, "2026-12-16");
  assert.ok(ko.includes(`<html lang="ko">`) && ko.includes("<h1>치이카와 팝업</h1>"));
  assert.ok(ko.includes(`<link rel="canonical" href="${SITE.origin}/e/abc_123">`));
  assert.equal(badge(ev, "2026-12-20", "ja"), "本日終了");
  assert.ok(renderNotFound("ja").includes("イベントが見つかりません"));
});

const items: ListItem[] = [
  { id: "a", title: "치이카와 팝업", category: "popup", region: "seongsu", startDate: "2026-12-10", endDate: "2026-12-20", i18n: { ja: "ちいかわポップアップ" } },
];

test("일본어 목록·첫 화면: 번역 제목, /ja 링크, 일본어 제목", () => {
  const all = upcomingItems(items, "2026-12-18");
  const list = renderListPage(all, "popup", "seongsu", "2026-12-18", "ja");
  assert.ok(list.includes("<title>ソンスのポップアップストア · 開催中(2026年12月) | OFFHOUR</title>"));
  assert.ok(list.includes(`href="/ja/e/a"`));
  assert.ok(list.includes("<b>ちいかわポップアップ</b>"));
  const home = renderHome(all, "2026-12-18", "ja");
  assert.ok(home.includes(`<link rel="canonical" href="${SITE.origin}/ja/">`));
  assert.ok(!home.includes("site-verification"));
});

test("사이트맵: 언어별 주소도 모두", () => {
  const xml = renderSitemap(upcomingItems(items, "2026-12-18"), "2026-12-18");
  for (const path of ["/", "/en", "/ja/popup/seongsu", "/zh-hans/e/a", "/zh-hant/popup"]) {
    assert.ok(xml.includes(`<loc>${SITE.origin}${path}</loc>`), path);
  }
});
