import assert from "node:assert/strict";
import { test } from "node:test";
import { groupsToMatch, isHiddenRoundup, summarize } from "../src/jobs/collect-popup-candidates";
import { extractAddress, extractFacts, extractHours, extractPeriod } from "../src/jobs/popup-facts";
import { addTokens, addVotes, assignGroups, emptyVotes, endedBy, pickTitle, titleTokens, topVote, type GroupMember } from "../src/jobs/popup-groups";
import { isRoundup, profile, relate } from "../../shared/popup-match";
import { toHit } from "../src/lib/naver";

// 아래 문장은 2026-12-14 네이버 검색 요약에서 실제로 나온 모양 (테스트용으로만 씀)
const POSTED = "2026-12-14";

test("extractPeriod: 범위 표기 여러 가지", () => {
  assert.deepEqual(extractPeriod("기간 12월 18일(금)~27일(일) 시간 매일", POSTED), { start: "2026-12-18", end: "2026-12-27" });
  assert.deepEqual(extractPeriod("기간: 2026년 12월 2일(수) ~ 12월 31일(목) / 매일", POSTED), { start: "2026-12-02", end: "2026-12-31" });
  assert.deepEqual(extractPeriod("2026.11.29(일)~12.27(일) 매일", POSTED), { start: "2026-11-29", end: "2026-12-27" });
  assert.deepEqual(extractPeriod("26년 12월 11일 - 27년 01월 10일 운영", POSTED), { start: "2026-12-11", end: "2027-01-10" });
  assert.deepEqual(extractPeriod("12월 18일부터 2027년 1월 3일까지", POSTED), { start: "2026-12-18", end: "2027-01-03" });
  assert.deepEqual(extractPeriod("2026년 12월 17일 목요일부터 12월 20일 일요일까지", POSTED), { start: "2026-12-17", end: "2026-12-20" });
  assert.deepEqual(extractPeriod("닷생본부'(12/17~20, 11:00~20:00)", POSTED), { start: "2026-12-17", end: "2026-12-20" });
  assert.deepEqual(extractPeriod("오는 18일부터 27일까지 성수동에서", POSTED), { start: "2026-12-18", end: "2026-12-27" });
  assert.deepEqual(extractPeriod("12월 4일부터 1월 31일까지", POSTED), { start: "2026-12-04", end: "2027-01-31" });
});

test("extractPeriod: 끝만, 연도 넘김, 버리는 경우", () => {
  assert.deepEqual(extractPeriod("올리브영N 성수에서 12월 28일까지 열려요", POSTED), { end: "2026-12-28" });
  assert.deepEqual(extractPeriod("(~2027년 1월 10일, 용산 아이파크몰)", POSTED), { end: "2027-01-10" });
  assert.deepEqual(extractPeriod("내년 1월 31일까지 이어지는 팝업", POSTED), { end: "2027-01-31" });
  assert.deepEqual(extractPeriod("지난 11월 18일부터 29일까지 운영했다", POSTED), {}); // "지난" = 다른(끝난) 이야기
  assert.deepEqual(extractPeriod("2023년 10월 20일~ 11월 26일까지", POSTED), {}); // 한참 전
  assert.deepEqual(extractPeriod("12월 31일~12월 1일", POSTED), {}); // 끝이 시작보다 앞
  assert.deepEqual(extractPeriod("평점 4.5 리뷰 1,200개", POSTED), {});
});

test("extractAddress: 서울 도로명 주소만", () => {
  assert.equal(extractAddress("장소 서울 성동구 연무장길 31-1 한정"), "서울 성동구 연무장길 31-1");
  assert.equal(extractAddress("위치 서울특별시 성동구 연무장5길 9-13, 렉트 커먼즈"), "서울 성동구 연무장5길 9-13");
  assert.equal(extractAddress("장소: 서울 용산구 한강대로23길 55 6층"), "서울 용산구 한강대로23길 55");
  assert.equal(extractAddress("성수동 연무장길 어딘가"), undefined);
});

test("extractHours: 숫자·한글 표기 → HH:MM~HH:MM", () => {
  assert.equal(extractHours("운영 시간: 10:30 - 20:30/토일 -21:00"), "10:30~20:30");
  assert.equal(extractHours("매일 오전 11시~오후 9시 장소"), "11:00~21:00");
  assert.equal(extractHours("매일 오전 10시 30분부터 오후 10시까지"), "10:30~22:00");
  assert.equal(extractHours("오전 11시~9시"), "11:00~21:00");
  assert.equal(extractHours("(14:18 ~ 24:43)"), undefined);
});

test("extractFacts: 없으면 undefined, 게시일 없으면 기간 생략", () => {
  assert.equal(extractFacts("성수 팝업 후기", "너무 좋았어요", POSTED), undefined);
  assert.deepEqual(extractFacts("어그 성수 팝업 12월 30일까지", undefined, POSTED), { end: "2026-12-30" });
  assert.deepEqual(extractFacts("어그 성수 팝업 12월 30일까지", "서울 성동구 연무장7길 16", undefined), { address: "서울 성동구 연무장7길 16" });
});

test("toHit: 요약(description)은 snippet으로 넘김 (저장은 안 함)", () => {
  assert.deepEqual(toHit({ title: "a 팝업", link: "https://blog.naver.com/a/1", description: "기간 <b>12월</b> 18일~27일", postdate: "20261214" }, "blog"), {
    title: "a 팝업",
    url: "https://blog.naver.com/a/1",
    postedAt: "2026-12-14",
    snippet: "기간 12월 18일~27일",
  });
});

test("titleTokens: 지역명·흔한 말·조사·날짜·잘린 끝 단어 제외, 붙여 쓴 이름도", () => {
  assert.deepEqual(titleTokens("오픈AI, 성수동에 국내 첫 챗GPT 팝업스토어 '닷생본부' 개설"), ["오픈ai", "챗gpt", "닷생본부"]);
  assert.deepEqual(titleTokens("성수 디즈니 스타라이트 빌리지 팝업 예약 및 후기(예약방법, 이벤...."), [
    "디즈니",
    "스타라이트",
    "빌리지",
    "디즈니스타라이트",
    "스타라이트빌리지",
  ]);
  assert.ok(titleTokens("성수 기묘한 이야기 팝업").includes("기묘한이야기"));
  assert.deepEqual(titleTokens("용산아이파크몰 12월 팝업 성수팝업"), []);
});

const m = (id: string, region: string, title: string, channel = "naver_blog", postedAt = "2026-12-10"): GroupMember => ({
  id,
  region,
  title,
  channel,
  postedAt,
});

test("assignGroups: 같은 팝업 글끼리, 지역별로, 단어 없는 글은 혼자", () => {
  const members = [
    m("1", "seongsu", "오픈AI, 성수동에 챗GPT 팝업 '닷생본부' 연다", "naver_news"),
    m("2", "seongsu", "[성수동팝업] 챗GPT팝업 닷생본부 예약 방법"),
    m("3", "seongsu", "챗GPT 팝업스토어 성수 닷생본부 예약"),
    m("4", "seongsu", "오픈AI, 성수서 챗GPT 팝업", "naver_news"),
    m("5", "seongsu", "성수 디즈니 팝업 예약 방법"),
    m("6", "seongsu", "디즈니 팝업 성수 스타라이트 빌리지"),
    m("7", "seongsu", "성수 팝업 후기"),
    m("8", "yongsan", "용산 디즈니 팝업 후기"),
  ];
  const { joins, created } = assignGroups(members, []);
  assert.equal(joins.size, 0);
  const ids = created.map((g) => g.members.map((x) => x.id).sort().join(",")).sort();
  assert.deepEqual(ids, ["1,2,3,4", "5,6", "7", "8"]);
  const gpt = created.find((g) => g.members.length === 4)!;
  assert.ok(gpt.tokens.includes("챗gpt"));
  assert.equal(pickTitle(gpt.members), "오픈AI, 성수동에 챗GPT 팝업 '닷생본부' 연다"); // 기사 제목 먼저
});

test("assignGroups: 지난 묶음의 단어와 맞으면 그 묶음에 붙음 (이번 주 글이 하나뿐이어도)", () => {
  const { joins, created } = assignGroups(
    [m("9", "seongsu", "닷생본부 다녀왔어요"), m("10", "yongsan", "닷생본부 용산 팝업")],
    [{ id: "g1", region: "seongsu", tokens: ["챗gpt", "닷생본부"] }],
  );
  assert.deepEqual([...joins.keys()], ["g1"]);
  assert.deepEqual(joins.get("g1")!.map((x) => x.id), ["9"]);
  assert.deepEqual(created.map((g) => g.members.map((x) => x.id)), [["10"]]); // 다른 지역 묶음에는 안 붙음
});

test("summarize·addVotes: 글 수·기사 수·첫/마지막 게시일·사실 정보 표", () => {
  const a = { ...m("1", "seongsu", "a", "naver_news", "2026-12-07"), facts: { start: "2026-12-17", end: "2026-12-20" } };
  const b = { ...m("2", "seongsu", "b", "naver_blog", "2026-12-13"), facts: { end: "2026-12-20", hours: "11:00~20:00" } };
  const s1 = summarize(null, [a], POSTED);
  const s2 = summarize(s1, [b, { ...m("3", "seongsu", "c"), postedAt: undefined }], POSTED);
  assert.deepEqual(s2, {
    count: 3,
    newsCount: 1,
    firstPostedAt: "2026-12-07",
    lastPostedAt: POSTED, // 게시일 모르는 글은 오늘로
    votes: { start: { "2026-12-17": 1 }, end: { "2026-12-20": 2 }, address: {}, hours: { "11:00~20:00": 1 } },
  });
  assert.deepEqual(addVotes(emptyVotes(), undefined), emptyVotes());
});

test("endedBy: 가장 많은 글이 말한 끝나는 날이 오늘보다 앞서면 끝난 묶음", () => {
  assert.equal(topVote({ "2026-12-20": 1, "2026-12-10": 3 }), "2026-12-10");
  assert.equal(topVote({ "2026-12-20": 2, "2026-12-10": 2 }), "2026-12-20"); // 같으면 먼저 나온 값
  assert.equal(endedBy({ end: { "2026-12-10": 3, "2026-12-20": 1 } }, "2026-12-16"), true);
  assert.equal(endedBy({ end: { "2026-12-16": 1 } }, "2026-12-16"), false); // 오늘 끝나면 아직
  assert.equal(endedBy({ end: {} }, "2026-12-16"), false);
  assert.equal(endedBy(undefined, "2026-12-16"), false);
});

test("groupsToMatch: 최근 묶음 + 오래전 삭제한 묶음 (겹치면 하나) → 삭제한 팝업의 새 글은 그 묶음에 붙음", () => {
  const recent = [{ id: "g1", region: "seongsu", tokens: ["디즈니"] }];
  const deleted = [
    { id: "g1", region: "seongsu", tokens: ["디즈니"] },
    { id: "old", region: "seongsu", tokens: ["챗gpt", "닷생본부"] }, // 45일보다 오래전에 삭제
  ];
  const open = groupsToMatch(recent, deleted);
  assert.deepEqual(open.map((g) => g.id), ["g1", "old"]);
  const { joins, created } = assignGroups([m("9", "seongsu", "닷생본부 다시 열린대요")], open);
  assert.deepEqual([...joins.keys()], ["old"]);
  assert.equal(created.length, 0);
});

test("assignGroups: 매일 글이 하나씩 들어와도 같은 팝업은 한 묶음 (2026-12-30)", () => {
  const titles = ["성수 메탈카드봇 팝업 후기", "메탈카드봇 팝업스토어 성수 예약", "성수동 메탈카드봇 팝업 다녀왔어요"];
  const first = assignGroups([m("d0", "seongsu", titles[0])], []);
  assert.deepEqual(first.created[0].tokens, ["메탈카드봇"]);
  const open = [{ id: "g", region: "seongsu", title: titles[0], tokens: first.created[0].tokens }];
  for (const t of titles.slice(1)) assert.deepEqual([...assignGroups([m("d", "seongsu", t)], open).joins.keys()], ["g"]);
});

test("titleTokens: 조사처럼 끝나는 지역명·흔한 말(여의도, 홀리데이)도 제외", () => {
  assert.deepEqual(titleTokens("여의도 더현대 서울 텔레토비 홀리데이 팝업"), ["텔레토비"]);
});

const p = (title: string, votes = {}, region = "seongsu", decided = false) => profile({ region, title, votes, decided });

test("relate: 팝업명이 맞으면 같은 팝업, 주소·기간이 어긋나면 비슷한 후보, 지역이 다르면 아님", () => {
  const a = "메탈카드봇 팝업 후기";
  const b = "성수 메탈카드봇 팝업 예약";
  const at = (address: string) => ({ address: { [address]: 1 } });
  const span = (start: string, end: string) => ({ start: { [start]: 1 }, end: { [end]: 1 } });
  assert.equal(relate(p(a), p(b))?.kind, "same");
  assert.equal(relate(p(a), p(b, {}, "yongsan")), null);
  assert.equal(relate(p(a, at("서울 성동구 연무장길 1")), p(b, at("서울 성동구 연무장길 2")))?.kind, "similar");
  assert.equal(relate(p(a, at("서울 용산구 한강대로23길 55")), p(b, at("서울 용산구 한강대로 23길 55")))?.kind, "same");
  assert.equal(relate(p(a, span("2026-12-01", "2026-12-10")), p(b, span("2026-12-20", "2026-12-30")))?.kind, "similar");
  assert.equal(relate(p(a, span("2026-12-01", "2026-12-20")), p(b, span("2026-12-10", "2026-12-30")))?.kind, "same");
});

test("relate: 주소만 같거나 흔한 말만 겹치면 묶지 않음", () => {
  const mall = { address: { "서울 송파구 올림픽로 300": 1 } };
  assert.equal(relate(p("잠실 롯데월드몰 놀티 팝업", mall, "songpa"), p("잠실 롯데월드몰 끌라베 팝업", mall, "songpa")), null);
  assert.equal(relate(p("성수 메탈카드봇 팝업 키링 굿즈"), p("성수 몬치치 팝업 키링 굿즈")), null);
});

test("relate: 모음글은 묶지 않음, 처리한 묶음에는 양쪽 팝업명이 맞아야 붙음", () => {
  assert.ok(isRoundup("성수 무료 팝업 4곳 총정리 | 해리포터"));
  assert.ok(isRoundup("용산 성수 더현대 서울 팝업 해리포터"));
  assert.ok(!isRoundup("성수 해리포터 팝업 총정리"));
  assert.equal(relate(p("성수 무료 팝업 4곳 총정리 | 해리포터"), p("성수 해리포터 팝업")), null);
  const done = p("성수 해리포터 팝업", {}, "seongsu", true);
  assert.equal(relate(p("해리포터 팝업 성수 예약"), done)?.kind, "same");
  assert.equal(relate(p("성수 몬치치 팝업 | 옆집 해리포터"), done), null);
});

test("relate: 처리한 팝업의 새 글은 팝업명을 잘못 뽑은 제목이어도 그 묶음에 붙음 (2027-01-02)", () => {
  const again = (title: string, done: string, region = "seongsu") => relate(p(title, {}, region), p(done, {}, region, true))?.kind;
  assert.equal(again("슈가슈가룬 홍대 수원 팝업 입장 방법과 굿즈 가격", "슈가슈가룬 팝업 스토어 홍대·수원 일정, 사전예약 방법", "hongdae"), "same");
  assert.equal(again("몬치치 해피 윈터 커플 마그넷 키링 출시! 성수 팝업스토어", "몬치치 해피 윈터 팝업스토어 오픈, 성수 팝업 일정"), "same");
  assert.equal(again("더현대 서울 목욕마켓 팝업 사우나 좋아하면 꼭 보세요", "더현대 서울 목욕마켓 새;신 후기: 새해 목욕바구니 꾸리기 팝업", "yeouido"), "same");
});

test("relate: 새 글에 다른 팝업명이 있으면 처리한 묶음에 묻히지 않음 (새 팝업이 숨겨지지 않게)", () => {
  const done = p("[뷰티소식] 성수 바이오던스×해리포터·반클리프 아펠 팝업", {}, "seongsu", true);
  assert.equal(relate(p("성수동 버츠비 팝업스토어｜립밤 뽑기, 옆은 바이오던스 해리포터"), done), null);
  const visit = p("올리브베러 팝업 12월 홍대 방문만 해도 간식 증정", {}, "hongdae", true);
  assert.equal(relate(p("[홍대 팝업] 방문만 해도 밴드에이드 증정, 유스이즈유어스", {}, "hongdae"), visit), null);
  // 묶음에 쌓인 단어(다른 글의 말)하고만 겹치면 아님
  const stacked = profile({ region: "seongsu", title: "올리브영 해리포터 성수 팝업", tokens: ["올리브영", "해리포터", "사쿠라"], decided: true });
  assert.equal(relate(p("르세라핌 사쿠라 꾸로셰 에디션｜성수 팝업 일정"), stacked), null);
});

test("isHiddenRoundup: 모음글은 목록에 올리지 않음, 글이 여럿 모인 묶음과 보통 팝업은 그대로", () => {
  assert.ok(isHiddenRoundup({ title: "2027년 1월 성수동 팝업스토어 15곳 총정리! 해리포터·디즈니", count: 1 }));
  assert.ok(!isHiddenRoundup({ title: "2027년 1월 성수동 팝업스토어 15곳 총정리! 해리포터·디즈니", count: 3 }));
  assert.ok(!isHiddenRoundup({ title: "성수 몬치치 팝업 후기", count: 1 }));
  assert.ok(!isHiddenRoundup({ title: "성수 베스티 bestie 팝업", count: 1 }));
});

test("addTokens: 묶음 제목이나 다른 새 글에도 나온 단어만 더함", () => {
  assert.deepEqual(addTokens(["챗gpt"], "챗GPT 팝업 닷생본부", [m("1", "seongsu", "닷생본부 팝업 몬치치")]), ["챗gpt", "닷생본부"]);
});

test("isRoundup: 이름 없는 총정리·다모인 글, 지역이 흔한 말뿐인 제목", () => {
  assert.ok(isRoundup("더현대 서울 연말 팝업 총정리! 니키(NICI) · 텔레토비"));
  assert.ok(isRoundup("1월 서울팝업 치이카와 해리포터 다모인 용산 성수"));
  assert.ok(!isRoundup("더현대 서울 와이쏘씨리얼즈 팝업스토어 총정리"));
});

test("assignGroups: 처리 전 묶음과 삭제한 묶음이 모두 맞으면 처리 전 묶음에 붙음", () => {
  const open = [
    { id: "gone", region: "seongsu", title: "올리브영 해리포터 팝업", tokens: ["올리브영", "해리포터"], decided: true },
    { id: "live", region: "seongsu", title: "성수 해리포터 팝업", tokens: ["해리포터"] },
  ];
  assert.deepEqual([...assignGroups([m("1", "seongsu", "올리브영 해리포터 팝업 예약")], open).joins.keys()], ["live"]);
});
