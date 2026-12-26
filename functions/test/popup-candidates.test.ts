import assert from "node:assert/strict";
import { test } from "node:test";
import {
  candidateId,
  checkTitle,
  popupKeywords,
  recentHits,
  sinceDate,
  toCandidates,
  type Search,
} from "../src/jobs/collect-popup-candidates";
import { runId } from "../src/lib/job-run";
import { plainText, postedDate, searchNaver, toHit } from "../src/lib/naver";

test("plainText: <b> 강조·엔티티 제거", () => {
  assert.equal(plainText("[<b>성수 팝업</b>] 명퉤(MTWEY) &amp; 사주 &#39;무료&#39;"), "[성수 팝업] 명퉤(MTWEY) & 사주 '무료'");
});

test("postedDate: 블로그 postdate, 뉴스 pubDate(서울 기준)", () => {
  assert.equal(postedDate({ postdate: "20261214" }), "2026-12-14");
  assert.equal(postedDate({ pubDate: "Mon, 14 Dec 2026 07:02:00 +0900" }), "2026-12-14");
  assert.equal(postedDate({ pubDate: "Sun, 13 Dec 2026 23:30:00 +0000" }), "2026-12-14"); // 서울은 다음 날
  assert.equal(postedDate({}), undefined);
});

test("toHit: 뉴스는 언론사 원문 링크, 링크·제목 없으면 버림", () => {
  assert.deepEqual(toHit({ title: "<b>팝업</b>", link: "https://n.news.naver.com/1", originallink: "https://press.example/1", pubDate: "Mon, 14 Dec 2026 07:02:00 +0900" }, "news"), {
    title: "팝업",
    url: "https://press.example/1",
    postedAt: "2026-12-14",
  });
  assert.equal(toHit({ title: "x", link: "javascript:alert(1)" }, "blog"), null);
  assert.equal(toHit({ title: "", link: "https://blog.naver.com/a/1" }, "blog"), null);
});

test("searchNaver: API HUB 주소·헤더, 오류는 throw", async () => {
  let seen: { url: string; headers: Record<string, string> } | undefined;
  const ok = async (url: string, init: { headers: Record<string, string> }) => {
    seen = { url, headers: init.headers };
    return { ok: true, status: 200, text: async () => JSON.stringify({ items: [{ title: "a 팝업", link: "https://blog.naver.com/a/1", postdate: "20261214" }] }) };
  };
  const hits = await searchNaver("blog", "성수 팝업", { id: "ID", secret: "SEC" }, { start: 101 }, ok);
  assert.equal(hits.length, 1);
  assert.match(seen!.url, /^https:\/\/naverapihub\.apigw\.ntruss\.com\/search\/v1\/blog\?query=%EC%84%B1/);
  assert.match(seen!.url, /display=100&start=101&sort=date/);
  assert.deepEqual(seen!.headers, { "X-NCP-APIGW-API-KEY-ID": "ID", "X-NCP-APIGW-API-KEY": "SEC" });
  const denied = async () => ({ ok: false, status: 401, text: async () => '{"errorCode":"200"}' });
  await assert.rejects(searchNaver("news", "q", { id: "", secret: "" }, {}, denied), /네이버 검색 news 401/);
});

test("popupKeywords: 12개 지역 × 2 + 건물 이름 2 = 26개", () => {
  const kws = popupKeywords();
  assert.equal(kws.length, 26);
  assert.deepEqual(kws.at(-2), { keyword: "더현대서울 팝업", region: "yeouido" });
  assert.deepEqual(kws[0], { keyword: "성수 팝업", region: "seongsu" });
  assert.deepEqual(kws[1], { keyword: "성수 팝업스토어", region: "seongsu" });
});

test("sinceDate: 오늘 포함 14일", () => {
  assert.equal(sinceDate("2026-12-14"), "2026-12-01");
  assert.equal(sinceDate("2027-01-03", 7), "2026-12-28");
});

test("checkTitle: 팝업·지역 이름(별칭)·끝난 기사", () => {
  assert.equal(checkTitle("성수 웨이팅 없는 데이트 코스", "seongsu"), "not-popup");
  assert.equal(checkTitle("향기로운 꽃은 늠름하게 핀다 팝업 일정", "yongsan"), "other-area");
  assert.equal(checkTitle("[잠실 팝업] 터치소울 홀리데이 팝업", "songpa"), null);
  assert.equal(checkTitle("더현대 서울 지하 1층 크리스마스 팝업 후기", "yeouido"), null);
  assert.equal(checkTitle("IFC몰 팝업스토어 다녀옴", "yeouido"), null);
  assert.equal(checkTitle("더현대 대구 팝업 후기", "yeouido"), "other-area");
  assert.equal(checkTitle("코엑스 POP-UP 오픈", "samseong"), null);
  assert.equal(checkTitle("동화약품, '비타비' 성수 팝업 성료…3일간 2200명", "seongsu"), "ended");
});

test("recentHits: 최신순으로 받다가 기간 밖 글이 나오면 멈춤", async () => {
  const page = (start: number) =>
    Array.from({ length: 100 }, (_, i) => ({
      title: `성수 팝업 ${start + i}`,
      url: `https://b/${start + i}`,
      postedAt: start === 1 ? "2026-12-10" : i < 50 ? "2026-12-02" : "2026-11-20",
    }));
  const starts: number[] = [];
  const search: Search = async (_k, _q, start) => {
    starts.push(start);
    return page(start);
  };
  const r = await recentHits(search, "blog", "성수 팝업", "2026-12-01");
  assert.deepEqual(starts, [1, 101]);
  assert.equal(r.calls, 2);
  assert.equal(r.hits.length, 150);
});

test("toCandidates: 같은 링크·같은 제목은 처음 것(앞 검색어)만", () => {
  const kwA = { keyword: "성수 팝업", region: "seongsu" };
  const kwB = { keyword: "용산 팝업", region: "yongsan" };
  const r = toCandidates([
    { kw: kwA, kind: "news", hits: [
      { title: "오픈AI, 성수에 첫 챗GPT 팝업", url: "https://a/1", postedAt: "2026-12-07" },
      { title: "[단독] 오픈AI, 성수에 첫 챗GPT 팝업!", url: "https://b/2", postedAt: "2026-12-07" },
      { title: "성수 맛집", url: "https://c/3" },
    ] },
    { kw: kwB, kind: "blog", hits: [
      { title: "오픈AI 성수 팝업, 용산 아님", url: "https://a/1" },
      { title: "용산 하이브 응원봉 팝업", url: "https://d/4", postedAt: "2026-12-04" },
    ] },
  ]);
  assert.deepEqual(r.candidates.map((c) => [c.region, c.channel, c.url]), [
    ["seongsu", "naver_news", "https://a/1"],
    ["yongsan", "naver_blog", "https://d/4"],
  ]);
  assert.equal(r.sameUrl, 1);
  assert.equal(r.sameTitle, 1);
  assert.equal(r.rejected["not-popup"], 1);
});

test("candidateId: URL SHA-1 앞 20자", () => {
  assert.equal(candidateId("https://a/1"), candidateId("https://a/1"));
  assert.match(candidateId("https://a/1"), /^[0-9a-f]{20}$/);
});

test("runId: 수동 실행(예정 시각이 10분 넘게 뒤)은 따로 기록", () => {
  const now = Date.parse("2026-12-14T07:20:00+09:00");
  assert.deepEqual(runId("collectPopupCandidates", "2026-12-20T14:00:00-08:00", now), {
    id: "collectPopupCandidates_manual_2026-12-13T22:20:00.000Z",
    manual: true,
  });
  // 정기 실행: 예정 시각 직후에 도착
  assert.deepEqual(runId("collectExhibitions", "2026-12-13T12:00:00-08:00", Date.parse("2026-12-14T05:00:02+09:00")), {
    id: "collectExhibitions_2026-12-13T12:00:00-08:00",
    manual: false,
  });
});
