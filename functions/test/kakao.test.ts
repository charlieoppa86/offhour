import assert from "node:assert/strict";
import { test } from "node:test";
import { geocodeAddress, trimAddressDetail } from "../src/lib/kakao";

test("trimAddressDetail: 층·괄호 떼기", () => {
  assert.equal(trimAddressDetail("서울 성동구 연무장길 20 2층 (성수동2가)"), "서울 성동구 연무장길 20");
  assert.equal(trimAddressDetail("서울 종로구 종로 1, 지하 1층"), "서울 종로구 종로 1");
  assert.equal(trimAddressDetail("서울 성동구 성수동2가 277-17 1층"), "서울 성동구 성수동2가 277-17");
  assert.equal(trimAddressDetail("서울 마포구 와우산로 94"), null);
});

type Call = { url: string; auth: string };

/** 경로별로 정해 둔 documents를 돌려주는 가짜 fetch */
function fakeFetch(routes: (url: URL) => unknown[] | undefined, calls: Call[] = []) {
  return async (url: string, init: { headers: Record<string, string> }) => {
    calls.push({ url, auth: init.headers.Authorization });
    const docs = routes(new URL(url));
    return { ok: true, status: 200, json: async () => ({ documents: docs ?? [] }) };
  };
}

const regionDocs = [
  { region_type: "B", region_1depth_name: "서울특별시", region_2depth_name: "성동구", region_3depth_name: "성수동2가" },
  { region_type: "H", region_1depth_name: "서울특별시", region_2depth_name: "성동구", region_3depth_name: "성수2가3동" },
];

test("geocodeAddress: 주소 검색 → 행정구역", async () => {
  const calls: Call[] = [];
  const fetchFn = fakeFetch((u) => {
    if (u.pathname.endsWith("search/address.json")) return [{ address_type: "ROAD_ADDR", x: "127.0565", y: "37.5446" }];
    if (u.pathname.endsWith("coord2regioncode.json")) return regionDocs;
  }, calls);
  const got = await geocodeAddress("서울 성동구 연무장길 20", "KEY", fetchFn);
  assert.deepEqual(got, {
    lat: 37.5446,
    lng: 127.0565,
    area: { sido: "서울특별시", gu: "성동구", legalDong: "성수동2가", adminDong: "성수2가3동" },
  });
  assert.equal(calls.length, 2);
  assert.equal(calls[0].auth, "KakaoAK KEY");
});

test("geocodeAddress: 층이 붙어 못 찾으면 뗀 주소로 다시, 구 전체 결과는 버림", async () => {
  const queries: string[] = [];
  const fetchFn = fakeFetch((u) => {
    if (u.pathname.endsWith("search/address.json")) {
      const q = u.searchParams.get("query")!;
      queries.push(q);
      return q === "서울 성동구 연무장길 20" ? [{ address_type: "ROAD_ADDR", x: "127", y: "37.5" }] : [{ address_type: "REGION", x: "1", y: "1" }];
    }
    if (u.pathname.endsWith("coord2regioncode.json")) return regionDocs;
  });
  const got = await geocodeAddress("서울 성동구 연무장길 20 2층", "KEY", fetchFn);
  assert.deepEqual(queries, ["서울 성동구 연무장길 20 2층", "서울 성동구 연무장길 20"]);
  assert.equal(got?.lat, 37.5);
});

test("geocodeAddress: 주소로 못 찾으면 장소 키워드 검색", async () => {
  const fetchFn = fakeFetch((u) => {
    if (u.pathname.endsWith("search/keyword.json")) return [{ x: "127.01", y: "37.48" }];
    if (u.pathname.endsWith("coord2regioncode.json")) return regionDocs;
  });
  const got = await geocodeAddress("예술의전당 한가람미술관", "KEY", fetchFn);
  assert.equal(got?.lng, 127.01);
});

test("geocodeAddress: 아무것도 못 찾으면 null", async () => {
  assert.equal(await geocodeAddress("없는 주소", "KEY", fakeFetch(() => [])), null);
});

test("geocodeAddress: API 오류는 throw", async () => {
  const fetchFn = async () => ({ ok: false, status: 401, json: async () => ({}) });
  await assert.rejects(geocodeAddress("서울 성동구 연무장길 20", "BAD", fetchFn), /401/);
});
