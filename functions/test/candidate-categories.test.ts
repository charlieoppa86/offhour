import assert from "node:assert/strict";
import { test } from "node:test";
import { fairAudienceOf, fairCategory, popupCategory, popupGenreOf } from "../../shared/candidate-categories";

// 제목은 2026-12-16 세 전시장 일정과 팝업 후보 묶음에서 실제로 나온 것 (테스트용으로만 씀)

test("fairCategory: B2C·B2B·세미나/학회·교육·취/창업·기타", () => {
  const cases: [string, string | undefined, string][] = [
    ["서울일러스트레이션페어V.22", "Exhibition", "b2c"],
    ["제32회 서울리빙디자인페어", "Exhibition", "b2c"],
    ["2027 맘스홀릭베이비 페어", "Exhibition", "b2c"],
    ["공룡파충류박람회", undefined, "b2c"],
    ["비템포 코리아 2026", "문화행사", "b2c"],
    ["제16회 서울국제조각페스타2027", "Exhibition", "b2c"], // "국제조각" 속 "제조"에 걸리지 않음
    ["국제 청소위생·건물관리·공동주택관리산업 전시회", "Exhibition", "b2b"],
    ["세미콘 코리아 2027", "Exhibition", "b2b"],
    ["제42회 국제 의료기기 및 병원설비 전시회", "Exhibition", "b2b"],
    ["2027 호텔페어", "Exhibition", "b2b"],
    ["바이오코리아 2027 국제컨벤션", "Exhibition", "seminar"],
    ["K-MEX 2027(한의약 및 통합의약 국제산업박람회)&회원 보수교육 학술세미나", "Exhibition", "seminar"],
    ["국제 학술대회", "Convention", "seminar"],
    ["2026 All-in-One 미국·영국 유학 박람회", "Pop-up/Event", "education"],
    ["2028학년도 대학편입 프리미엄 설명회", "Convention", "education"], // 교육이 세미나보다 먼저
    ["2027 대한민국 교육박람회", "Exhibition", "education"],
    ["해외 이민 박람회", undefined, "education"],
    ["2027 프랜차이즈 창업 박람회", "Exhibition", "career"],
    ["청년 일자리 채용박람회", undefined, "career"],
    ["성동자이 리버뷰 입주박람회", "전시회", "other"], // 단어 없음
    ["2027 서울국제스포츠레저산업전", "Exhibition", "other"], // 소비자용·업계 단어가 섞임
    ["EV트렌드코리아 2027", "Exhibition", "other"],
  ];
  for (const [title, kind, expected] of cases) assert.equal(fairCategory(title, kind).audience, expected, title);
  assert.deepEqual(fairCategory("2027 서울국제스포츠레저산업전").hints, ["+레저", "-산업"]);
});

test("fairAudienceOf: 지금 분류 값은 그대로, 옛 값(consumer 등)·없음은 제목으로 다시 매김", () => {
  assert.equal(fairAudienceOf("seminar", "서울일러스트레이션페어").audience, "seminar");
  assert.equal(fairAudienceOf("consumer", "2026 미국 유학 박람회").audience, "education");
  assert.equal(fairAudienceOf(undefined, "세미콘 코리아 2027").audience, "b2b");
});

test("popupCategory: 제목·구별 단어로 패션/뷰티·F&B·엔터테인먼트·리빙·IT/테크·기타", () => {
  const cases: [string, string[], string][] = [
    ["'프리미엄만 모았다' 데상트, 신세계 강남서 팝업 전개", ["데상트", "패딩"], "fashion_beauty"],
    ["토리든 성수이로 팝업스토어 두 곳 일정과 혜택 총정리", [], "fashion_beauty"],
    ["신세계 강남점 하츠 베이커리 팝업", ["하츠베이커리", "디저트"], "fnb"],
    ["세븐일레븐, 성수동서 하정우 와인 팝업", ["와인"], "fnb"],
    ["SAMG엔터, 용산 아이파크몰서 '메탈카드봇' 첫 팝업스토어", ["메탈카드봇"], "entertainment"],
    ["용산 아이파크몰 산리오캐릭터즈 물음표 상점 팝업", ["산리오"], "entertainment"],
    ["시몬스, 연말 프리미엄 침대 수요 공략…신세계百 강남점 팝업", [], "living"],
    ["홍대팝업 [ 삼성전자 갤럭시 Z 폴드8 체험 팝업 ]", [], "tech"],
    ["12월 성수 팝업 데이트, 직접 가보고 추천하는 2곳", [], "other"],
    ["성수동 산책 코스와 팝업", [], "other"], // "산책" 속 "책"에 걸리지 않음
    ["daily 팝업 모음", [], "other"], // 영어 "ai"가 "daily"에 걸리지 않음
  ];
  for (const [title, tokens, expected] of cases) assert.equal(popupCategory(title, tokens).genre, expected, title);
  assert.deepEqual(popupCategory("성수 버버리 팝업 오픈런").hints, ["버버리"]);
});

test("popupGenreOf: 저장된 분류(운영자가 고친 값 포함)는 그대로, 없으면 제목으로", () => {
  assert.equal(popupGenreOf("tech", "신세계 강남점 하츠 베이커리 팝업"), "tech");
  assert.equal(popupGenreOf(undefined, "신세계 강남점 하츠 베이커리 팝업"), "fnb");
  assert.equal(popupGenreOf("unknown", "용산 치이카와 팝업"), "entertainment");
});
