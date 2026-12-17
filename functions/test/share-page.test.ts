import assert from "node:assert/strict";
import { test } from "node:test";
import {
  badge,
  esc,
  pageTitle,
  period,
  renderEventPage,
  renderNotFound,
  safeUrl,
  SITE,
  deviceOf,
  storeRedirect,
  toShareEvent,
  type ShareEvent,
} from "../src/web/share-page";

const ev: ShareEvent = {
  id: "abc_123",
  title: "오프아워 성수 팝업",
  brand: "오프아워 브랜드",
  category: "popup",
  region: "seongsu",
  startDate: "2026-12-01",
  endDate: "2026-12-20",
  address: "서울 성동구 연무장길 1",
  openingHours: "11:00~20:00 (월 휴무)",
  imageUrl: "https://example.com/a.jpg",
  officialUrl: "https://instagram.com/offhour",
  sourceName: "브랜드 공식 인스타그램",
};

test("미리보기(OG) 태그: 제목·기간·설명·이미지·주소 (카카오톡·iMessage 카드)", () => {
  const html = renderEventPage(ev, "2026-12-16");
  assert.match(html, /<meta property="og:title" content="오프아워 성수 팝업 \(12\.1~12\.20\)">/);
  assert.match(html, /<meta property="og:description" content="12\.1 ~ 12\.20 · 서울 성동구 연무장길 1 · 11:00~20:00 \(월 휴무\)">/);
  assert.match(html, /<meta property="og:image" content="https:\/\/example\.com\/a\.jpg">/);
  assert.ok(html.includes(`<meta property="og:url" content="${SITE.origin}/e/abc_123">`));
  assert.match(html, /<title>오프아워 성수 팝업 성수 팝업 \(12\.1~12\.20\) \| 오프아워<\/title>/);
  assert.match(html, /"@type":"Event"/);
  assert.match(html, /D-4/);
});

test("이미지가 없거나 https가 아니면 앱 아이콘으로 미리보기", () => {
  const html = renderEventPage({ ...ev, imageUrl: "http://example.com/a.jpg" }, "2026-12-16");
  assert.ok(html.includes(`<meta property="og:image" content="${SITE.origin}/brand/app-icon.png">`));
  assert.ok(!html.includes('class="hero"'));
});

test("행사 정보는 이스케이프: 태그·스크립트가 HTML로 들어가지 않음", () => {
  const html = renderEventPage(
    { ...ev, title: '<script>alert(1)</script>"x', officialUrl: "javascript:alert(1)", brand: "</script><b>" },
    "2026-12-16",
  );
  assert.ok(!html.includes("<script>alert(1)</script>"));
  assert.ok(html.includes("&lt;script&gt;alert(1)&lt;/script&gt;&quot;x"));
  assert.ok(!html.includes("javascript:alert"));
  // JSON-LD 안에서도 </script>로 빠져나갈 수 없음
  const ld = html.slice(html.indexOf("application/ld+json"), html.indexOf("</script>", html.indexOf("application/ld+json")));
  assert.ok(!ld.includes("</script><b>"));
  assert.equal(esc(`<a href="x">'&`), "&lt;a href=&quot;x&quot;&gt;&#39;&amp;");
});

test("safeUrl: http(s)만, httpsOnly면 https만", () => {
  assert.equal(safeUrl("https://a.com/x"), "https://a.com/x");
  assert.equal(safeUrl("http://a.com/x"), "http://a.com/x");
  assert.equal(safeUrl("http://a.com/x", true), undefined);
  assert.equal(safeUrl("javascript:alert(1)"), undefined);
  assert.equal(safeUrl("not a url"), undefined);
});

test("상태 배지: 시작 전 · D-n · 오늘 마감 · 끝난 행사", () => {
  assert.equal(badge(ev, "2026-11-30"), "12.1 시작");
  assert.equal(badge(ev, "2026-12-16"), "D-4");
  assert.equal(badge(ev, "2026-12-20"), "오늘 마감");
  assert.equal(badge(ev, "2026-12-21"), "끝난 행사");
});

test("끝난 행사: 안내 + 같은 지역 지금 열리는 행사, 지도 버튼 없음", () => {
  const html = renderEventPage(ev, "2026-12-21", [
    { id: "next_1", title: "다음 팝업", category: "popup", startDate: "2026-12-10", endDate: "2026-12-31" },
  ]);
  assert.match(html, /끝난 행사예요/);
  assert.match(html, /성수에서 지금 열리는 행사/);
  assert.match(html, /href="\/e\/next_1"/);
  assert.ok(!html.includes("네이버 지도"));
});

test("설치 버튼: '곧 출시' 문구 없이 /app 버튼 하나, 공유 페이지는 from=share. App Store 스마트 배너", () => {
  const html = renderEventPage(ev, "2026-12-16");
  assert.ok(!html.includes("곧 출시"));
  assert.ok(html.includes(`<a class="btn primary" href="/app?from=share">오프아워 앱 받기</a>`));
  assert.ok(html.includes(`<meta name="apple-itunes-app" content="app-id=${SITE.appStoreId}">`));
});

test("storeRedirect: iPhone·iPad → App Store, Android → Google Play(설치 경로 표시), PC·iPadOS(Mac처럼 보임) → null", () => {
  const iphone = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 KAKAOTALK 11.0";
  const android = "Mozilla/5.0 (Linux; Android 15; SM-S928N) AppleWebKit/537.36 Chrome/131.0 Mobile Safari/537.36";
  const mac = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Safari/605.1.15";
  assert.equal(storeRedirect(iphone, "share"), `https://apps.apple.com/kr/app/id${SITE.appStoreId}`);
  assert.equal(
    storeRedirect(android, "share"),
    `https://play.google.com/store/apps/details?id=${SITE.playPackage}&referrer=utm_source%3Dshare%26utm_medium%3Dweb`,
  );
  assert.equal(storeRedirect(android, "<script>"), `https://play.google.com/store/apps/details?id=${SITE.playPackage}`);
  assert.equal(storeRedirect(mac), null);
  assert.equal(storeRedirect(undefined), null);
  assert.equal(deviceOf("Mozilla/5.0 (iPad; CPU OS 17_0 like Mac OS X)"), "ios");
});

test("행사 페이지: 종류·지역 칩이 목록 페이지로 이어지고 이동 경로(BreadcrumbList)가 있음", () => {
  const html = renderEventPage(ev, "2026-12-16");
  assert.ok(html.includes(`href="/popup/seongsu"`));
  assert.ok(html.includes(`"@type":"BreadcrumbList"`));
});

test("toShareEvent: 공개 행사만, 필수 값이 없으면 null", () => {
  const doc = { ...ev, status: "published" } as Record<string, unknown>;
  assert.equal(toShareEvent("abc_123", doc)?.title, "오프아워 성수 팝업");
  assert.equal(toShareEvent("abc_123", { ...doc, status: "hidden" }), null);
  assert.equal(toShareEvent("abc_123", { ...doc, status: "deleted" }), null);
  assert.equal(toShareEvent("abc_123", { ...doc, title: "  " }), null);
  assert.equal(toShareEvent("abc_123", undefined), null);
});

test("제목에 지역·종류 (검색·탭 제목)", () => {
  assert.equal(pageTitle({ ...ev, category: "exhibition", region: "jongno" }), "오프아워 성수 팝업 종로 전시 (12.1~12.20) | 오프아워");
  assert.match(renderNotFound(), /찾을 수 없는 행사예요/);
});

test("기간: 해를 넘기면 연도를 붙임 (장기 전시)", () => {
  assert.equal(period("2026-12-01", "2026-12-20"), "12.1 ~ 12.20");
  assert.equal(period("2023-06-15", "2027-05-30"), "2023.6.15 ~ 2027.5.30");
  const html = renderEventPage({ ...ev, startDate: "2023-06-15", endDate: "2027-05-30" }, "2026-12-16");
  assert.match(html, /<meta property="og:title" content="오프아워 성수 팝업 \(2023\.6\.15~2027\.5\.30\)">/);
});

test("박람회: 제목·칩에 \"박람회\", 문서 종류 fair 유지", () => {
  const fair = { ...ev, category: "fair" as const, region: "samseong" };
  assert.match(pageTitle(fair), /삼성 박람회 \(12\.1~12\.20\)/);
  assert.match(renderEventPage(fair, "2026-12-16"), /<a class="chip" href="\/fair">박람회<\/a>/);
  assert.equal(toShareEvent("f1", { ...ev, category: "fair", status: "published" })?.category, "fair");
  assert.equal(toShareEvent("f2", { ...ev, category: "weird", status: "published" })?.category, "popup");
});
