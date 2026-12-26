import assert from "node:assert/strict";
import { test } from "node:test";
import { GeoPoint } from "firebase-admin/firestore";
import { eventFields, hasChanges, resolvePlace, type Kakao } from "../src/jobs/collect-exhibitions";
import { admissionOf, cultcode, fetchSeoulExhibitions, seoulToday, toExhibition, type Exhibition, type SeoulRow } from "../src/jobs/seoul-events";

// 실제 응답(2026-12-13, sample 키) 모양
const row: SeoulRow = {
  CODENAME: "전시/미술",
  GUNAME: "서초구",
  TITLE: "  [예술의전당] 겨울 특별전  ",
  DATE: "2026-12-18~2027-04-04",
  PLACE: "예술의전당 한가람미술관",
  ORG_NAME: "예술의전당",
  ORG_LINK: "https://www.sac.or.kr/",
  MAIN_IMG: "https://culture.seoul.go.kr/cmmn/file/getImage.do?atchFileId=abc&thumb=Y",
  STRTDATE: "2026-12-18 00:00:00.0",
  END_DATE: "2027-04-04 00:00:00.0",
  LAT: "37.4786",
  LOT: "127.0118",
  HMPG_ADDR: "https://culture.seoul.go.kr/culture/culture/cultureEvent/view.do?cultcode=160198&menuNo=200008",
  PRO_TIME: "10:00~19:00 (월 휴관)",
  IS_FREE: "유료",
};

test("toExhibition: 제목의 HTML 엔티티 풀기", () => {
  const ex = toExhibition({ ...row, TITLE: "제58회 정기전 &ldquo;형상조각의 오늘&rdquo; &#8231; &lt;특별&gt;" }, "2026-12-13") as Exhibition;
  assert.equal(ex.title, "제58회 정기전 “형상조각의 오늘” ‧ <특별>");
});

test("cultcode", () => {
  assert.equal(cultcode(row.HMPG_ADDR), "160198");
  assert.equal(cultcode("https://example.com"), null);
});

test("toExhibition: 필드 변환", () => {
  assert.deepEqual(toExhibition(row, "2026-12-13"), {
    source: "seoul_api",
    sourceId: "160198",
    title: "[예술의전당] 겨울 특별전",
    brand: "예술의전당",
    startDate: "2026-12-18",
    endDate: "2027-04-04",
    openingHours: "10:00~19:00 (월 휴관)",
    admission: "paid",
    imageUrl: row.MAIN_IMG,
    officialUrl: "https://www.sac.or.kr/",
    gu: "서초구",
    place: "예술의전당 한가람미술관",
    point: { lat: 37.4786, lng: 127.0118 },
  });
});

test("toExhibition: 건너뛰기", () => {
  assert.equal(toExhibition(row, "2027-04-05"), "ended");
  assert.equal(toExhibition({ ...row, HMPG_ADDR: "" }, "2026-12-13"), "no-id");
  assert.equal(toExhibition({ ...row, TITLE: " " }, "2026-12-13"), "no-title");
  assert.equal(toExhibition({ ...row, STRTDATE: "", END_DATE: "", DATE: "" }, "2026-12-13"), "bad-date");
});

test("toExhibition: 기관명 '기타'는 브랜드로 안 씀, 공식 링크 없으면 문화포털 링크, 80자 제한, 좌표 뒤바뀜", () => {
  const ex = toExhibition(
    { ...row, ORG_NAME: "기타", ORG_LINK: "", TITLE: "가".repeat(100), LAT: "127.0118", LOT: "37.4786" },
    "2026-12-13",
  ) as Exhibition;
  assert.equal(ex.brand, undefined);
  assert.equal(ex.officialUrl, row.HMPG_ADDR);
  assert.equal(Array.from(ex.title).length, 80);
  assert.deepEqual(ex.point, { lat: 37.4786, lng: 127.0118 });
  const noPoint = toExhibition({ ...row, LAT: "0", LOT: "0" }, "2026-12-13") as Exhibition;
  assert.equal(noPoint.point, undefined);
});

test("seoulToday: 서울 기준 날짜", () => {
  assert.equal(seoulToday(new Date("2026-12-12T15:30:00Z")), "2026-12-13");
});

test("fetchSeoulExhibitions: 1,000건씩 끝까지, 오류 코드는 throw", async () => {
  const urls: string[] = [];
  const page = (n: number) => Array.from({ length: n }, () => row);
  const fetchFn = async (url: string) => {
    urls.push(url);
    const start = Number(url.split("/")[6]);
    const rows = start === 1 ? page(1000) : page(200);
    return { ok: true, status: 200, text: async () => JSON.stringify({ culturalEventInfo: { list_total_count: 1200, RESULT: { CODE: "INFO-000" }, row: rows } }) };
  };
  const rows = await fetchSeoulExhibitions("KEY", fetchFn);
  assert.equal(rows.length, 1200);
  assert.equal(urls.length, 2);
  assert.match(urls[0], /\/KEY\/json\/culturalEventInfo\/1\/1000\/%EC%A0%84%EC%8B%9C%2F%EB%AF%B8%EC%88%A0$/);

  const bad = async () => ({ ok: true, status: 200, text: async () => JSON.stringify({ RESULT: { CODE: "INFO-100", MESSAGE: "인증키가 유효하지 않습니다." } }) });
  await assert.rejects(fetchSeoulExhibitions("BAD", bad), /INFO-100/);
  // 실제로 받은 XML 오류 응답
  const xml = async () => ({ ok: true, status: 200, text: async () => "<RESULT><CODE>ERROR-335</CODE><MESSAGE><![CDATA[샘플데이터(샘플키:sample) 는 한번에 최대 5건을 넘을 수 없습니다.]]></MESSAGE></RESULT>" });
  await assert.rejects(fetchSeoulExhibitions("sample", xml), /ERROR-335: 샘플데이터/);
});

const ex = toExhibition(row, "2026-12-13") as Exhibition;

function fakeKakao(area: Partial<{ gu: string; legalDong: string; adminDong: string }> | null, road = "서울 서초구 남부순환로 2406"): Kakao & { calls: number } {
  const k = {
    calls: 0,
    area: async () => {
      k.calls++;
      return area ? { sido: "서울특별시", gu: area.gu ?? "서초구", legalDong: area.legalDong, adminDong: area.adminDong } : null;
    },
    address: async () => {
      k.calls++;
      return road;
    },
  };
  return k;
}

test("resolvePlace: 카카오로 동 → 지역, 도로명 주소 + 장소", async () => {
  const kakao = fakeKakao({ legalDong: "서초동", adminDong: "서초3동" });
  const got = await resolvePlace(ex, undefined, kakao);
  assert.deepEqual(got, { status: "ok", region: "gangnam", address: "서울 서초구 남부순환로 2406 (예술의전당 한가람미술관)", kakaoCalls: 2 });
});

test("resolvePlace: 규칙 없는 구는 카카오 안 부르고 밖", async () => {
  const kakao = fakeKakao({ legalDong: "상계동" });
  assert.deepEqual(await resolvePlace({ ...ex, gu: "노원구" }, undefined, kakao), { status: "outside", kakaoCalls: 0 });
  assert.equal(kakao.calls, 0);
});

test("resolvePlace: 동이 11개 지역 밖이면 주소 조회 없이 밖", async () => {
  const kakao = fakeKakao({ legalDong: "방배동" });
  assert.equal((await resolvePlace(ex, undefined, kakao)).status, "outside");
  assert.equal(kakao.calls, 1);
});

test("resolvePlace: 좌표가 같으면 저장된 지역·주소 재사용", async () => {
  const kakao = fakeKakao({ legalDong: "서초동" });
  const old = { region: "gangnam", address: "예전 주소", geo: new GeoPoint(37.4786, 127.0118) };
  assert.deepEqual(await resolvePlace(ex, old, kakao), { status: "ok", region: "gangnam", address: "예전 주소", kakaoCalls: 0 });
});

test("resolvePlace: 카카오 없으면 구 전체 지역만 (용산 O, 서초 X)", async () => {
  assert.deepEqual(await resolvePlace({ ...ex, gu: "용산구", place: "국립중앙박물관" }, undefined, null), {
    status: "ok",
    region: "yongsan",
    address: "서울 용산구 국립중앙박물관",
    kakaoCalls: 0,
  });
  assert.equal((await resolvePlace(ex, undefined, null)).status, "unresolved");
});

test("resolvePlace: 카카오 오류(한도 초과 등)면 구만으로 판정", async () => {
  const broken: Kakao = { area: async () => { throw new Error("400"); }, address: async () => null };
  assert.equal((await resolvePlace({ ...ex, gu: "종로구" }, undefined, broken)).status, "ok");
  assert.equal((await resolvePlace(ex, undefined, broken)).status, "unresolved");
});

test("hasChanges: 같으면 false, 기간·좌표가 바뀌면 true, 없던 선택 필드는 null과 같음", () => {
  const place = { region: "gangnam", address: "주소" };
  const fields = eventFields(ex, place);
  const stored = { ...fields, brand: fields.brand, status: "published", createdAt: 1, updatedBy: "job" } as Record<string, unknown>;
  assert.equal(hasChanges(fields, stored), false);
  assert.equal(hasChanges(eventFields({ ...ex, endDate: "2027-05-01" }, place), stored), true);
  assert.equal(hasChanges(eventFields({ ...ex, point: { lat: 37.5, lng: 127 } }, place), stored), true);
  const { openingHours: _omit, ...withoutHours } = stored;
  assert.equal(hasChanges(eventFields({ ...ex, openingHours: undefined }, place), withoutHours), false);
});

test("번역된 기존 행사: 제목이 그대로면 번역 제목 검색어를 유지 → 매일 덮어쓰지 않음 (2026-12-26)", () => {
  const place = { region: "gangnam", address: "주소" };
  const translated = ["Spring Exhibition", "春の展示"];
  const stored = { ...eventFields(ex, place, translated), status: "published" } as Record<string, unknown>;
  // 예전 방식(번역 제목 없이)이면 검색어가 달라 매번 "바뀜"이었음
  assert.equal(hasChanges(eventFields(ex, place), stored), true);
  assert.equal(hasChanges(eventFields(ex, place, translated), stored), false);
  assert.ok((stored.searchTokens as string[]).includes("sp"));
});

test("admissionOf: 서울시 IS_FREE 무료·유료만, 그 밖은 모름", () => {
  assert.equal(admissionOf("무료"), "free");
  assert.equal(admissionOf(" 유료 "), "paid");
  assert.equal(admissionOf(""), undefined);
  assert.equal(admissionOf("기타"), undefined);
  assert.equal(admissionOf(undefined), undefined);
});
