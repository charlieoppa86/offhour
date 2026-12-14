import assert from "node:assert/strict";
import { test } from "node:test";
import { GeoPoint } from "firebase-admin/firestore";
import * as collect from "../src/jobs/collect-exhibitions";
import { pickUnique } from "../src/jobs/collect-exhibitions";
import {
  fetchCultureDetail,
  fetchCultureExhibitions,
  parseCultureXml,
  toCultureExhibition,
  withDetail,
  type CultureItem,
} from "../src/jobs/culture-events";
import { isSameEvent, titleKey } from "../src/jobs/dedupe";
import { fallbackAddress, type Exhibition } from "../src/jobs/seoul-events";

// 공식 가이드(2024-12) 응답 칸 이름 그대로
const item: CultureItem = {
  serviceName: "공연/전시",
  seq: "301234",
  title: "  한국 근현대 미술거장 특별전 &lt;100년의 울림&gt; ",
  startDate: "20261124",
  endDate: "20270131",
  place: "더 갤러리 호수",
  realmName: "전시",
  area: "서울",
  sigungu: "송파구",
  thumbnail: "http://www.culture.go.kr/upload/rdf/26/11/show_2026112412.jpg",
  gpsX: "127.1060",
  gpsY: "37.5050",
};

const xml = (items: CultureItem[], total = items.length) =>
  `<?xml version="1.0" encoding="UTF-8"?><response><header><resultCode>00</resultCode><resultMsg>NORMAL SERVICE.</resultMsg></header>` +
  `<body><totalCount>${total}</totalCount><PageNo>1</PageNo><numOfrows>100</numOfrows><items>` +
  items.map((i) => `<item>${Object.entries(i).map(([k, v]) => `<${k}>${v}</${k}>`).join("")}</item>`).join("") +
  `</items></body></response>`;

const gatewayError = `<OpenAPI_ServiceResponse><cmmMsgHeader><errMsg>SERVICE ERROR</errMsg>
<returnAuthMsg>SERVICE_KEY_IS_NOT_REGISTERED_ERROR</returnAuthMsg><returnReasonCode>30</returnReasonCode></cmmMsgHeader></OpenAPI_ServiceResponse>`;

test("parseCultureXml: 항목·엔티티·CDATA, 오류는 throw", () => {
  const page = parseCultureXml(xml([item, { ...item, seq: "2", title: "<![CDATA[A & B]]>" }], 7));
  assert.equal(page.totalCount, 7);
  assert.equal(page.items[0].title, "한국 근현대 미술거장 특별전 <100년의 울림>");
  assert.equal(page.items[1].title, "A & B");
  // 원본이 엔티티를 두 번 적어 보내는 경우 ("&amp;ldquo;" → "“")
  const twice = toCultureExhibition({ ...item, title: parseCultureXml(xml([{ ...item, title: "정기전 &amp;ldquo;형상조각의 오늘&amp;rdquo;" }])).items[0].title }, "2026-12-14") as Exhibition;
  assert.equal(twice.title, "정기전 “형상조각의 오늘”");
  assert.throws(() => parseCultureXml(gatewayError), /문화정보 API 30/);
  assert.throws(() => parseCultureXml("<response><header><resultCode>99</resultCode><resultMsg>X</resultMsg></header></response>"), /99: X/);
  assert.throws(() => parseCultureXml("nope"), /PARSE-ERROR/);
});

test("toCultureExhibition: 필드 변환 (경도·위도, http 이미지 → https)", () => {
  assert.deepEqual(toCultureExhibition(item, "2026-12-14"), {
    source: "culture_api",
    sourceId: "301234",
    title: "한국 근현대 미술거장 특별전 <100년의 울림>",
    startDate: "2026-11-24",
    endDate: "2027-01-31",
    imageUrl: "https://www.culture.go.kr/upload/rdf/26/11/show_2026112412.jpg",
    gu: "송파구",
    place: "더 갤러리 호수",
    point: { lat: 37.505, lng: 127.106 },
  });
});

test("toCultureExhibition: 건너뛰기", () => {
  assert.equal(toCultureExhibition({ ...item, seq: "" }, "2026-12-14"), "no-id");
  assert.equal(toCultureExhibition({ ...item, title: " " }, "2026-12-14"), "no-title");
  assert.equal(toCultureExhibition({ ...item, endDate: "2026" }, "2026-12-14"), "bad-date");
  assert.equal(toCultureExhibition({ ...item, endDate: "20261213" }, "2026-12-14"), "ended");
  assert.equal(toCultureExhibition({ ...item, area: "부산" }, "2026-12-14"), "not-seoul");
  assert.equal(toCultureExhibition({ ...item, title: "[온라인 특별전] 막걸리" }, "2026-12-14"), "online");
  const noGu = toCultureExhibition({ ...item, sigungu: "", gpsX: "0", gpsY: "0" }, "2026-12-14") as Exhibition;
  assert.equal(noGu.gu, "");
  assert.equal(noGu.point, undefined);
});

test("withDetail: 주소·링크·포스터, 구를 모르면 주소에서", () => {
  const ex = toCultureExhibition({ ...item, sigungu: "" }, "2026-12-14") as Exhibition;
  const d = withDetail(ex, {
    placeAddr: "서울특별시 송파구 올림픽로 300",
    officialUrl: "https://hosu.example/show",
    imageUrl: "https://www.culture.go.kr/upload/poster.jpg",
  });
  assert.equal(d.gu, "송파구");
  assert.equal(d.officialUrl, "https://hosu.example/show");
  assert.equal(d.imageUrl, "https://www.culture.go.kr/upload/poster.jpg");
  assert.equal(fallbackAddress(d), "서울 송파구 올림픽로 300 (더 갤러리 호수)");
  assert.equal(withDetail(ex, null), ex);
});

test("fetchCultureExhibitions: 100건씩, 서울·전시(D000), Decoding 키 인코딩", async () => {
  const urls: string[] = [];
  const page1 = Array.from({ length: 100 }, (_, i) => ({ ...item, seq: String(i + 1) }));
  const fakeFetch = async (url: string) => {
    urls.push(url);
    return { ok: true, status: 200, text: async () => (urls.length === 1 ? xml(page1, 130) : xml([item], 130)) };
  };
  const items = await fetchCultureExhibitions("a+b/c==", fakeFetch);
  assert.equal(items.length, 101);
  assert.equal(urls.length, 2);
  assert.match(urls[0], /^https:\/\/apis\.data\.go\.kr\/B553457\/cultureinfo\/realm2\?serviceKey=a%2Bb%2Fc%3D%3D&/);
  assert.match(urls[0], /realmCode=D000/);
  assert.match(urls[0], /sido=%EC%84%9C%EC%9A%B8/);
  assert.match(urls[1], /PageNo=2/);

  const denied = async () => ({ ok: false, status: 401, text: async () => gatewayError });
  await assert.rejects(fetchCultureExhibitions("k", denied), /문화정보 API 30/);
});

test("fetchCultureDetail: 상세 한 건", async () => {
  const body = xml([{ seq: "1", placeAddr: "서울특별시 중구 을지로 281", url: "https://ddp.example", imgUrl: "http://www.culture.go.kr/p.jpg" }]);
  const d = await fetchCultureDetail("1", "k", async () => ({ ok: true, status: 200, text: async () => body }));
  assert.deepEqual(d, { placeAddr: "서울특별시 중구 을지로 281", officialUrl: "https://ddp.example", imageUrl: "https://www.culture.go.kr/p.jpg" });
});

test("titleKey·isSameEvent: 앞 기관명·띄어쓰기·문장부호 무시, 구가 다르면 다름", () => {
  assert.equal(titleKey("[소마미술관] 국립현대미술관미술은행 소장품기획전 《군락: 여섯 개의 뜰》"), "국립현대미술관미술은행소장품기획전군락여섯개의뜰");
  const seoul = { title: "[소마미술관] 국립현대미술관미술은행 소장품기획전 《군락: 여섯 개의 뜰》", gu: "송파구" };
  assert.ok(isSameEvent(seoul, { title: "국립현대미술관 미술은행 소장품기획전 군락: 여섯 개의 뜰", gu: "송파구" }));
  assert.ok(!isSameEvent(seoul, { title: "군락: 여섯 개의 뜰 - 국립현대미술관미술은행 소장품기획전", gu: "" }));
  assert.ok(isSameEvent({ title: "[오윤] 소장자료 기획전 오윤 판화", gu: "" }, { title: "소장자료 기획전 오윤 판화 (서울시립)", gu: "종로구" }));
  assert.ok(!isSameEvent(seoul, { ...seoul, gu: "종로구" }));
  assert.ok(!isSameEvent({ title: "봄", gu: "" }, { title: "봄 특별전", gu: "" })); // 짧은 제목은 포함 관계로 안 묶음
});

test("pickUnique: 서울시 먼저, 기존 다른 문서·수동 등록과 같으면 건너뜀, 자기 문서는 유지", () => {
  const base = { startDate: "2026-12-01", endDate: "2027-01-31", place: "", gu: "송파구" };
  const s1: Exhibition = { ...base, source: "seoul_api", sourceId: "1", title: "[호수] 100년의 울림 특별전" };
  const c1: Exhibition = { ...base, source: "culture_api", sourceId: "9", title: "100년의 울림 특별전" };
  const c2: Exhibition = { ...base, source: "culture_api", sourceId: "8", title: "수동으로 넣은 전시회" };
  const c3: Exhibition = { ...base, source: "culture_api", sourceId: "7", title: "새로운 겨울 기획전시" };

  const r = pickUnique([s1, c1, c2, c3], [
    { id: "manual-abc", title: "수동으로 넣은 전시회", gu: "송파구" },
    { id: "culture_api_7", title: "새로운 겨울 기획전시", gu: "송파구" },
  ]);
  assert.deepEqual(r.picked.map((e) => e.sourceId), ["1", "7"]);
  assert.equal(r.duplicates, 2);

  // 문화정보 문서가 먼저 있었으면(그날 서울시 실패) 서울시 쪽을 건너뜀 → 문서는 계속 하나
  const r2 = pickUnique([s1, c1], [{ id: "culture_api_9", title: "100년의 울림 특별전", gu: "송파구" }]);
  assert.deepEqual(r2.picked.map((e) => e.source), ["culture_api"]);
});

test("spaced: 호출 사이 최소 간격", async () => {
  const { spaced } = collect;
  const times: number[] = [];
  const f = spaced(async () => times.push(Date.now()), 40);
  await Promise.all([f(), f(), f()]);
  assert.ok(times[1] - times[0] >= 35 && times[2] - times[1] >= 35, String(times));
});

test("needsDetail: 새 행사·좌표 변경·공식 링크 없음일 때만", () => {
  const { needsDetail } = collect;
  const ex = toCultureExhibition(item, "2026-12-14") as Exhibition;
  const geo = new GeoPoint(37.505, 127.106);
  assert.equal(needsDetail(ex, undefined), true);
  assert.equal(needsDetail(ex, { geo, officialUrl: "https://x" }), false);
  assert.equal(needsDetail(ex, { geo }), true); // 예전에 상세 실패
  assert.equal(needsDetail(ex, { geo: new GeoPoint(37.6, 127.0), officialUrl: "https://x" }), true);
  assert.equal(needsDetail({ ...ex, gu: "노원구" }, undefined), false);
});
