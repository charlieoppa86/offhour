import { popupDraft } from "./popup-draft";
import { REGION_ALIASES } from "./popup-regions";

/**
 * 두 팝업 후보가 같은 팝업인지 판단 (2026-12-30). Cloud Functions(묶기)와 관리자 웹("비슷한 후보" 표시)이 함께 씁니다.
 * AI 없이 제목 단어와 글에서 찾은 기간·주소만 봅니다.
 *
 * - 같은 지역 + 팝업명이 맞음 → "same" (묶음)
 * - 팝업명은 일부만 겹치지만 주소나 기간이 같음 → "same"
 * - 팝업명이 맞아도 주소가 다르거나 기간이 겹치지 않음 → "similar" (따로 두고 표시만)
 * - 이미 처리한 묶음과는 더 엄격하게: 양쪽 팝업명이 맞거나, 제목끼리 이름이 겹치고 새 글에 다른 팝업명이 없을 때만 (2027-01-02)
 * - 주소만 같음, 지역이 다름, "팝업 10곳 총정리" 같은 모음글 → null
 */

const STOP = new Set(
  (
    "팝업 팝업스토어 스토어 popup pop up store 후기 예약방법 방문 방문기 방문후기 다녀왔어요 다녀옴 다녀온 다녀왔다 예약 사전예약 현장 " +
    "오픈 오픈일 오픈런 개최 개설 진행 운영 운영시간 일정 기간 정보 방법 총정리 정리 추천 가볼만한곳 가볼만한 가볼 만한 곳 굿즈 " +
    "위치 주차 입장 이벤트 사은품 할인 한정 한정판 무료 데이트 코스 핫플 서울 서울시 동 역 연다 열어 선봬 선보여 첫 국내 " +
    "오프라인 브랜드 신상 신제품 제품 컬렉션 월 일 년 주말 평일 연말 겨울 크리스마스 홀리데이 오늘 이번 소식 리뷰 솔직후기 " +
    "꿀팁 팁 체험 행사 기념 출시 공개 맞아 함께 위해 기간한정 대기 웨이팅 시간 가격 및 어디 까지 부터 단독 포토 영상 종합 " +
    "the and 성수동 용산구 마포구 성동구 송파구 종로구 중구 강남구 서울숲 연무장길 의 에서 뷰티 혜택 맛집 세일 결국 마을 " +
    "트리 점등 카페 패션 전시 가기 전 꼭 확인 확인할 처음 지금 당장 가지 성공 선착순 수령 구매 구매후기 나들이 소개 모음 " +
    "best top 리스트 투어 놀거리 볼거리 가족 아이 근황 증정 마감 연장 성황 성황리 북적 흥행 개막 개점 열흘간 이틀간 " +
    "3일간 확대 접점 소비자 마련 고객 스탬프 포토존 2026 2027 2028 내돈내산 놀거리 " +
    // 장소 이름: 여러 팝업이 한 건물에 열려 다른 팝업끼리 묶이게 만듦
    "아이파크몰 아이파크 몰 백화점 현대백화점 더현대 더현대서울 롯데백화점 신세계 신세계백화점 롯데월드몰 스타필드 코엑스몰 ifc ifc몰 " +
    "메가스토어 아트리움 본점 본관 지하 층 매장 ak플라자 ak 플라자 스위트파크 식품관 리빙파크 도파민스테이션 현백 신세계백화점강남 " +
    // 2026-12-30 후보 글 4,190개에서 여러 지역·여러 팝업 제목에 두루 나온 말 (팝업을 구별하지 못함)
    "수원 판교 판교점 도산 부산 대구 광화문 ddp 영등포 없이 없는 있는 있을까 하는 받는 가는 보고 사면 이상 만 원 만나 만난 구경 구경후기 나들 " +
    "선물 연말선물 디저트 인형 캐릭터 링크 링크공유 공유 특전 첫날 키링 솔직 비교 종류 입장료 실내 품절 재고 내일 직접 장소 라인업 쇼핑 한국 일본 " +
    "귀여운 안내 시작 마지막 감성 시공 무료입장 케이크 조건 아이랑 최대 가도 신년 md 이유 가득한 네이버 일상 하루 세트 층별 엽서 공식 콜라보 " +
    "당일 트렌드 lab 제작 메뉴 베이커리 판매 에디션 vs 구성 공간 대형 전에 가챠 한자리 협업 열리 하우스 개장 럭키드로우 럭키 오후 오전 핫한 동선 " +
    "즐기 상륙 사전 요즘 가이드 초콜릿 열린 필수 떴다 공략 포토카드 분위기 서울놀거리 추가 솔직후기 특별한 특별전 마켓 서울팝업 seoul korea new " +
    "open feat 사진 사진팁 스티커 피규어 가방 랜덤박스 예약제 사전예약제 네이버예약 플래그십 플래그십스토어 놀이터 전국 지역별 추천템 줄 진짜 드디어 " +
    "맛 신메뉴 겹겹 쫀득 주차장 주차비 잠옷 얼리버드 온다 간다 열렸습니다 다녀온후기 방문기 구경함 핵심 요금 실내데이트 여자친구선물 남자친구선물 프랑스 명품 독일 층 회차 규칙 특별 소원 엔터 무조 덕후 어른들 방문만 해도 ak몰 한국"
  ).split(" "),
);

/** 단어 끝 조사 (3글자 이상 한글 단어만 떼어 냄: "성수동에" → "성수동") */
const PARTICLE = /(에서|으로|까지|부터|에|서|의|을|를|은|는|과|와|도|로|가|이)$/;
const ALL_ALIASES = Object.values(REGION_ALIASES).flat().map((a) => a.toLowerCase());
const isFiller = (rest: string) => rest === "" || STOP.has(rest) || STOP.has(rest.replace(/(팝업|팝업스토어)$/, ""));
/** "성수", "성수역", "성수팝업", "잠실점팝업스토어", "용산아이파크몰" */
const isPlace = (w: string) => ALL_ALIASES.some((a) => w.startsWith(a) && isFiller(w.slice(a.length).replace(/^(동|역|점|구)/, "")));
const isCommon = (w: string) => w.length < 2 || STOP.has(w) || isPlace(w);

/** 제목 → 비교용 단어. compound: 이웃한 두 단어를 붙인 것 (한 단어가 두 번 세어지지 않게 따로 표시) */
function tokenize(title: string): { words: string[]; compounds: string[] } {
  let t = title.normalize("NFC").toLowerCase();
  // 검색 결과 제목이 "...."로 잘렸으면 마지막 단어도 잘린 것이라 버림 ("이벤....")
  t = t.replace(/\S*(?:\.{2,}|…)\s*$/, " ").replace(/\.{2,}|…/g, " ");
  const words: { w: string; at: number }[] = [];
  t.split(/[^0-9a-z가-힣]+/).forEach((raw, at) => {
    let w = raw;
    // 조사를 떼기 전에도 봄: "여의도"·"홀리데이"의 끝 글자는 조사가 아님
    if (!w || isCommon(w)) return;
    if (/^[가-힣]{3,}$/.test(w) && PARTICLE.test(w)) w = w.replace(PARTICLE, "");
    if (/^[0-9a-z]+[가-힣]{1,2}$/.test(w) && PARTICLE.test(w)) w = w.replace(PARTICLE, ""); // "ai와", "챗gpt부터"
    if (/..(팝업|팝업스토어)$/.test(w)) w = w.replace(/(팝업|팝업스토어)$/, ""); // "챗gpt팝업", "뷰티팝업"
    if (/^\d+$/.test(w) || /^\d+(월|일|년|시|분|원|만|천|층|위|주년|주차|곳|개|명|팀|종|차|탄|편|일까지|일부터|일간|주간|일자|만원|천원)$/.test(w)) return;
    if (isCommon(w)) return;
    words.push({ w, at });
  });
  // 띄어쓰기만 다른 이름도 맞도록 제목에서 바로 이웃한 두 한글 단어를 붙인 것도 넣음 ("기묘한 이야기" ↔ "기묘한이야기")
  const single = new Set(words.map((x) => x.w));
  const compounds = new Set<string>();
  for (let i = 0; i + 1 < words.length; i++) {
    const [a, b] = [words[i], words[i + 1]];
    if (b.at === a.at + 1 && /^[가-힣]+$/.test(a.w) && /^[가-힣]+$/.test(b.w) && !single.has(a.w + b.w)) compounds.add(a.w + b.w);
  }
  return { words: [...single], compounds: [...compounds] };
}

export function titleTokens(title: string): string[] {
  const { words, compounds } = tokenize(title);
  return [...words, ...compounds];
}

/** 팝업명 단어: 행사명 초안(따옴표 안 이름, "팝업" 앞 낱말)에 든 단어 */
export const nameTokens = (title: string): string[] => titleTokens(popupDraft({ title }).title);

/**
 * 여러 팝업을 모은 글 ("팝업 10곳 총정리", "BEST 7", 지역 3곳 이상, 이름 없이 "더현대 서울 연말 팝업 총정리").
 * 이름으로 묶으면 다른 팝업끼리 이어지므로 묶지 않음
 */
export function isRoundup(title: string): boolean {
  if (/\d+\s*(곳|군데|선(?!물)|가지 팝업)|\bbest\b|top\s?\d|지역별|층별|다\s?모인|팝업(스토어)? ?(투어|코스|일정 총정리)|\d+주차/i.test(title)) return true;
  if (Object.values(REGION_ALIASES).filter((names) => names.some((n) => title.includes(n))).length >= 3) return true;
  const before = title.match(/^(.*?)팝업(?:스토어)?\s*총정리/)?.[1];
  return before !== undefined && titleTokens(before).length === 0;
}

export type Votes = Record<string, number>;
type FactVotes = { start?: Votes; end?: Votes; address?: Votes };

export type Matchable = {
  region: string;
  title?: string;
  /** 묶음에 쌓인 구별 단어 */
  tokens?: string[];
  votes?: FactVotes;
  /** 운영자가 이미 처리한 묶음이면 더 엄격하게 봄 (잘못 붙으면 새 팝업이 조용히 숨겨짐) */
  decided?: boolean;
};

export type Profile = {
  region: string;
  /** 비교용 단어: 쌓인 구별 단어 + 제목 단어 */
  words: Set<string>;
  /** 제목에 직접 나온 단어 (쌓인 단어에는 다른 글의 말이 섞임) */
  titleWords: Set<string>;
  names: Set<string>;
  votes: FactVotes;
  roundup: boolean;
  decided: boolean;
};

export function profile(m: Matchable): Profile {
  const title = m.title ?? "";
  const titleWords = titleTokens(title);
  return {
    region: m.region,
    words: new Set([...(m.tokens ?? []).filter((w) => !isCommon(w)), ...titleWords]),
    titleWords: new Set(titleWords),
    names: new Set(title ? nameTokens(title) : []),
    votes: m.votes ?? {},
    roundup: isRoundup(title),
    decided: m.decided ?? false,
  };
}

const top = (v: Votes | undefined) => Object.entries(v ?? {}).sort((a, b) => b[1] - a[1])[0]?.[0];
const addressKey = (a: string) => a.replace(/\s/g, "");

/** 기간·주소가 같은지(same) 어긋나는지(conflict) */
function compareFacts(a: FactVotes, b: FactVotes): { same: boolean; conflict: boolean } {
  const [as, ae, bs, be] = [top(a.start), top(a.end), top(b.start), top(b.end)];
  const apart = (!!as && !!be && as > be) || (!!bs && !!ae && bs > ae);
  const samePeriod = !!ae && ae === be && (!as || !bs || as === bs);
  const aAddr = Object.keys(a.address ?? {}).map(addressKey);
  const bAddr = Object.keys(b.address ?? {}).map(addressKey);
  const sameAddress = aAddr.some((x) => bAddr.includes(x));
  const otherAddress = aAddr.length > 0 && bAddr.length > 0 && !sameAddress;
  return { same: samePeriod || sameAddress, conflict: apart || otherAddress };
}

export type Relation = { kind: "same" | "similar"; shared: string[] };

/**
 * 이미 처리한 묶음(b)과 같은 팝업으로 볼지. 팝업명을 잘못 뽑은 제목("슈가슈가룬 홍대 수원 팝업 …")도 알아보도록
 * 두 제목에 모두 나온 단어로 판단합니다. 새 글에 겹치지 않는 팝업명이 따로 있으면 다른 팝업입니다
 * ("버츠비 팝업"은 바이오던스×해리포터 기사에 묻히지 않음).
 */
function sameAsDecided(a: Profile, b: Profile, shared: string[], inA: boolean, inB: boolean, sameFacts: boolean): boolean {
  if (inA && (inB || sameFacts)) return true;
  const both = shared.filter((w) => a.titleWords.has(w) && b.titleWords.has(w));
  const distinctive = both.length >= 2 || both.some((w) => w.length >= 3);
  return distinctive && (inA || (inB && a.names.size === 0));
}

/** a: 새 글(또는 묶음), b: 견줄 묶음 */
export function relate(a: Profile, b: Profile): Relation | null {
  if (a.region !== b.region || a.roundup || b.roundup) return null;
  const shared = [...a.words].filter((w) => b.words.has(w));
  if (shared.length === 0) return null;
  // 붙인 단어("디즈니스타라이트")는 그 조각과 함께 세지 않음
  const distinct = shared.filter((w) => !shared.some((x) => x !== w && w.length > x.length && w.includes(x)));
  const inA = distinct.some((w) => a.names.has(w));
  const inB = distinct.some((w) => b.names.has(w));
  const strict = a.decided || b.decided;
  const facts = compareFacts(a.votes, b.votes);
  const same = strict ? sameAsDecided(a, b, distinct, inA, inB, facts.same) : distinct.length >= 2 || inA || inB || facts.same;
  if (!same) return null;
  return { kind: facts.conflict ? "similar" : "same", shared: distinct };
}
