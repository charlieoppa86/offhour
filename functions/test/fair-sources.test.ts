import assert from "node:assert/strict";
import { test } from "node:test";
import { fairAddress } from "../../shared/fair-venues";
import {
  audienceHint,
  normalizeHomepage,
  parseCoexDetail,
  parseCoexList,
  parseKintexDetail,
  parseKintexList,
  parsePeriod,
  parseSetecDetail,
  parseSetecList,
} from "../src/jobs/fair-sources";

// 2026-12-16 실제 페이지 구조를 줄여 옮긴 것

const COEX_ITEM = (slug: string, title: string, date: string, hall: string, cate = "Exhibition") => `
<li class='BlogPost-item'><div class='BlogEventItem'>
<a href='https://www.coex.co.kr/exhibitions/${slug}/?var_page=1&search_start_date=2026.12.16&list_type=LIST' class='BlogEventItem-link'>
  <div class='BlogEventItemHover'><img src='https://www.coex.co.kr/wp-content/uploads/2026/11/${slug}.png' class='BlogEventItemHover-img' alt='' ></div>
  <div class='BlogEventItemCont'><div class='BlogEventItemCont-inner'>
    <p class='BlogEventItemCont-cate pink'>${cate}</p>
    <h4 class='BlogEventItemCont-tit'>${title}</h4>
    <div class='BlogEventItemContMeta'>
      <div class='BlogEventItemCont-date'>${date}</div>
      <div class='BlogEventItemCont-hall'>${hall}</div>
    </div>
  </div></div>
</a></div></li>`;

test("parsePeriod: 세 전시장 표기 모두", () => {
  assert.deepEqual(parsePeriod("2026.12.18 - 2026.12.19"), { startDate: "2026-12-18", endDate: "2026-12-19" });
  assert.deepEqual(parsePeriod("기간 : 2026-12-17 ~ 2026-12-20"), { startDate: "2026-12-17", endDate: "2026-12-20" });
  assert.deepEqual(parsePeriod("2026.12.19~2026.12.20"), { startDate: "2026-12-19", endDate: "2026-12-20" });
  assert.deepEqual(parsePeriod("2027.1.3"), { startDate: "2027-01-03", endDate: "2027-01-03" });
});

test("parsePeriod: 없는 날짜·거꾸로 된 기간은 버림", () => {
  assert.equal(parsePeriod("2026.02.30 - 2026.03.01"), null);
  assert.equal(parsePeriod("2026.12.20 - 2026.12.18"), null);
  assert.equal(parsePeriod("미정"), null);
});

test("normalizeHomepage: 주소 앞에 https 붙이고, 주소가 아니면 버림", () => {
  assert.equal(normalizeHomepage("beaverrocks.com"), "https://beaverrocks.com/");
  assert.equal(normalizeHomepage(" https://ocreo.kr/ "), "https://ocreo.kr/");
  assert.equal(normalizeHomepage("--"), undefined);
  assert.equal(normalizeHomepage("없음"), undefined);
});

test("코엑스 목록: 행사명·기간·관·분류·포스터, 상세 주소는 검색 조건을 뗀 주소로", () => {
  const html = COEX_ITEM("illust-v22", "서울일러스트레이션페어V.22", "2026.12.24 - 2026.12.27", "Hall C") +
    COEX_ITEM("winter", "2026 강남아이즈 미디어 윈터페스타", "2026.12.03 - 2026.12.27", "K-POP 광장", "Pop-up/Event");
  const items = parseCoexList(html);
  assert.equal(items.length, 2);
  assert.equal(items[0].url, "https://www.coex.co.kr/exhibitions/illust-v22/");
  assert.equal(items[0].title, "서울일러스트레이션페어V.22");
  assert.equal(items[0].startDate, "2026-12-24");
  assert.equal(items[0].endDate, "2026-12-27");
  assert.equal(items[0].hall, "Hall C");
  assert.equal(items[0].kind, "Exhibition");
  assert.equal(items[0].imageUrl, "https://www.coex.co.kr/wp-content/uploads/2026/11/illust-v22.png");
  assert.equal(items[1].kind, "Pop-up/Event");
  assert.notEqual(items[0].sourceId, items[1].sourceId);
  // 같은 주소면 검색 조건이 달라도 같은 번호
  assert.equal(parseCoexList(html.replace("var_page=1", "var_page=3"))[0].sourceId, items[0].sourceId);
});

test("코엑스 상세: 관람 시간·입장료·주최·홈페이지만, 담당자 연락처는 읽지 않음", () => {
  const html = `
  <a href="" target="_blank" class="EventDetailThumbLink-link reservation"><span>티켓 예약</span></a>
  <a href="https://ocreo.kr/" target="_blank" class="EventDetailThumbLink-link url"><span>홈페이지 바로가기</span></a>
  <p class="SingleScheduleTitle">관람 시간</p><div class="SingleScheduleCont">
  <dl class='EventTimeItem'><dt class='EventTimeItemTitle'>12/24(목) - 12/27(일)</dt>
  <dd class='EventTimeItemText'><p class='EventTimeItemText-txt'>10:00 - 18:00</p></dd></dl></div>
  <p class="SingleScheduleTitle">관람 장소</p>
  <div class='EventDetailBoxBody-item'><div class='EventDetailBoxBodyTitle'>입장료</div>
  <div class='EventDetailBoxBodyText'><p class='EventDetailBoxBodyText-txt'>성인 15,000원</p></div></div>
  <div class='EventDetailBoxBody-item'><div class='EventDetailBoxBodyTitle'>주최</div>
  <div class='EventDetailBoxBodyText'><p class='EventDetailBoxBodyText-txt'>(주)오씨메이커스</p></div></div>
  <div class='EventDetailBoxBody-item'><div class='EventDetailBoxBodyTitle'>담당자</div>
  <div class='EventDetailBoxBodyText'><p class='EventDetailBoxBodyText-txt'>홍길동 Email: a@b.kr</p></div></div>`;
  const d = parseCoexDetail(html);
  assert.deepEqual(d, {
    hours: "12/24(목) - 12/27(일) 10:00 - 18:00",
    fee: "성인 15,000원",
    organizer: "(주)오씨메이커스",
    homepage: "https://ocreo.kr/",
  });
});

test("세텍 목록·상세: 번호로 상세 주소, 주석 속 담당자는 무시, 입장료 '미정'은 비움", () => {
  const list = `
  <li><a href="#" onclick="fn_view('2264'); return false;">
    <div class="img"><img src="/file/viewImg.do?fIdx=3758" alt="x"></div>
    <div class="txt"><strong>Beaver Rocks 인디게임 &amp; 컬처 페스티벌</strong>
    <ul><li>기간 : 2026-12-18 ~ 2026-12-20</li><li>장소 : 제1전시실, 제2전시실</li></ul></div>
  </a></li>`;
  const [item] = parseSetecList(list);
  assert.equal(item.sourceId, "2264");
  assert.equal(item.url, "https://www.setec.or.kr/front/schedule/view.do?sIdx=2264");
  assert.equal(item.title, "Beaver Rocks 인디게임 & 컬처 페스티벌");
  assert.equal(item.hall, "제1전시실, 제2전시실");
  assert.equal(item.imageUrl, "https://www.setec.or.kr/file/viewImg.do?fIdx=3758");

  const view = `
  <li><strong class="tit">시간</strong><p>오전 10시 ~ 오후 6시</p></li>
  <li><strong class="tit">주최</strong><p>(재)스마일게이트퓨처랩</p></li>
  <li><strong class="tit">전화번호</strong><p>031-000-0000</p></li>
  <!--li><strong class="tit">담당자</strong><p>홍길동</p></li-->
  <li><strong class="tit">홈페이지</strong><p><a href="beaverrocks.com">beaverrocks.com</a></p></li>
  <li><strong class="tit">입장료</strong><p>미정</p></li>`;
  assert.deepEqual(parseSetecDetail(view), {
    hours: "오전 10시 ~ 오후 6시",
    fee: undefined,
    organizer: "(재)스마일게이트퓨처랩",
    homepage: "https://beaverrocks.com/",
  });
});

test("킨텍스 목록·상세: 기본 이미지는 비움, 관 이름 쉼표 정리, '관 람 시 간'처럼 띄어 쓴 이름", () => {
  const list = `
  <a class="btn-square-item green" href="javascript:fnView('./view.do', 26080613);">
    <span class="event-label-ko">문화행사</span>
    <img onerror="this.src='/public/common/images/tmp/thum_384x480_2.png'"  src="/imageView.do?atchmnflNo=469331&amp;fileseq=1" alt="">
    <div class="item-subject">문구전 2026 겨울</div>
    <div class="item-client">
        전시홀 6B
        ,
        전시홀 6C
    </div>
    <div class="item-date">2026.12.19~2026.12.20</div>
  </a>
  <a class="btn-square-item red" href="javascript:fnView('./view.do', 26112702);">
    <span class="event-label-ko">전시회</span>
    <img src="/public/common/images/tmp/thum_384x480_1.png" alt="기본이미지"/>
    <div class="item-subject">성동자이 리버뷰 입주박람회</div>
    <div class="item-client">전시홀 8A-1</div>
    <div class="item-date">2026.12.19~2026.12.20</div>
  </a>`;
  const items = parseKintexList(list);
  assert.equal(items.length, 2);
  assert.equal(items[0].url, "https://www.kintex.com/web/ko/event/view.do?seq=26080613");
  assert.equal(items[0].hall, "전시홀 6B, 전시홀 6C");
  assert.equal(items[0].kind, "문화행사");
  assert.equal(items[0].imageUrl, "https://www.kintex.com/imageView.do?atchmnflNo=469331&fileseq=1");
  assert.equal(items[1].imageUrl, undefined);

  const view = `
  <li><div class="title">기 간</div><div class="info">2026-12-19 ~ 2026-12-20</div></li>
  <li><div class="title">주 최</div><div class="info">(주)코믹월드</div></li>
  <li><div class="title">관 람 시 간</div><div class="info">12:00~17:00</div></li>
  <li><div class="title">입 장 료</div><div class="info">일반 입장권 10,000원</div></li>
  <tr><th scope="row">홈페이지</th><td><a class="font-color-blue" href="https://comicw.co.kr/moongu/">https://comicw.co.kr/moongu/</a></td>
  <th scope="row">담당자</th><td>홍길동</td></tr>`;
  assert.deepEqual(parseKintexDetail(view), {
    hours: "12:00~17:00",
    fee: "일반 입장권 10,000원",
    organizer: "(주)코믹월드",
    homepage: "https://comicw.co.kr/moongu/",
  });
});

test("audienceHint: 2026-12-16 실제 일정 제목으로 소비자용·대상 아님·확인 필요", () => {
  const cases: [string, string | undefined, string][] = [
    ["서울일러스트레이션페어V.22", "Exhibition", "consumer"],
    ["제32회 서울리빙디자인페어", "Exhibition", "consumer"],
    ["2027 맘스홀릭베이비 페어", "Exhibition", "consumer"],
    ["2027 서울커피엑스포", "Exhibition", "consumer"],
    ["공룡파충류박람회", undefined, "consumer"],
    ["비템포 코리아 2026", "문화행사", "consumer"],
    ["2027 서울 코베 베이비페어&유아교육전", undefined, "consumer"],
    ["제16회 서울국제조각페스타2027", "Exhibition", "consumer"], // "국제조각" 속 "제조"에 걸리지 않음
    ["2027 청소년 진로 페스티벌", undefined, "consumer"], // "청소년" 속 "청소"에 걸리지 않음
    ["국제 청소위생·건물관리·공동주택관리산업 전시회", "Exhibition", "trade"],
    ["세미콘 코리아 2027", "Exhibition", "trade"],
    ["인터배터리 2027", "Exhibition", "trade"],
    ["제42회 국제 의료기기 및 병원설비 전시회", "Exhibition", "trade"],
    ["2027 호텔페어", "Exhibition", "trade"],
    ["2026 All-in-One 미국·영국 유학 박람회", "Pop-up/Event", "trade"],
    ["성동자이 리버뷰 입주박람회", "전시회", "trade"],
    ["2027 대한민국 교육박람회", "Exhibition", "trade"],
    ["2027 서울국제스포츠레저산업전", "Exhibition", "unsure"],
    ["EV트렌드코리아 2027", "Exhibition", "unsure"],
  ];
  for (const [title, kind, expected] of cases) {
    assert.equal(audienceHint(title, kind).audience, expected, title);
  }
  assert.deepEqual(audienceHint("2027 서울국제스포츠레저산업전").hints, ["+레저", "-산업"]);
});

test("fairAddress: 도로명 주소 뒤 괄호에 전시장·관 (좌표 변환은 괄호를 떼고 찾음)", () => {
  assert.equal(fairAddress("coex", "Hall C"), "서울 강남구 영동대로 513 (코엑스 Hall C)");
  assert.equal(fairAddress("setec"), "서울 강남구 남부순환로 3104 (세텍)");
});
