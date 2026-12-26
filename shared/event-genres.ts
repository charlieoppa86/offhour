import { found, popupGenres, POPUP_GENRE_LABELS } from "./candidate-categories";
import type { EventCategory } from "./event-schema";

/**
 * 행사 관심 분류 (앱 홈 칩, 2026-12-26, db.md 2-1 `genres`). 종류마다 칩이 다릅니다.
 *
 * - AI를 쓰지 않고 제목·장소 단어로 자동 분류합니다 (운영자 결정).
 * - 단서가 여러 분류에 걸치면 모두 넣습니다 (한 행사가 여러 칩에 보여도 됨, 운영자 결정).
 * - 단서가 없으면 빈 배열: 앱에서는 "전체"에서만 보입니다.
 * - 2026-12-26 측정 (공개 행사 158개 + 팝업 후보 44개): 전시 분류 없음 3%, 팝업 분류 없음 27%·잘못 붙은 칩 약 5%.
 *
 * Cloud Functions(전시 수집·관리자 저장 검사)와 관리자 웹(등록 폼 미리 채우기)이 함께 씁니다.
 * 앱 화면 이름은 lib/l10n (다국어). 코드를 바꾸면 lib/data/event_genres.dart도 함께 고칩니다.
 */
export const EVENT_GENRES = {
  popup: ["fashion_beauty", "fnb", "entertainment", "living", "tech"],
  exhibition: ["art", "photo", "craft", "experience", "history"],
  fair: ["art", "living", "food", "family", "beauty", "hobby"],
} as const satisfies Record<EventCategory, readonly string[]>;

export type EventGenre<C extends EventCategory = EventCategory> = (typeof EVENT_GENRES)[C][number];

/** 관리자 웹 이름 (앱은 lib/l10n) */
export const EVENT_GENRE_LABELS: { [C in EventCategory]: Record<EventGenre<C>, string> } = {
  popup: {
    fashion_beauty: POPUP_GENRE_LABELS.fashion_beauty,
    fnb: POPUP_GENRE_LABELS.fnb,
    entertainment: POPUP_GENRE_LABELS.entertainment,
    living: POPUP_GENRE_LABELS.living,
    tech: POPUP_GENRE_LABELS.tech,
  },
  exhibition: { art: "미술", photo: "사진", craft: "디자인·공예", experience: "미디어아트·체험", history: "역사·과학" },
  fair: {
    art: "아트·일러스트",
    living: "리빙·인테리어",
    food: "푸드·음료",
    family: "반려동물·육아",
    beauty: "뷰티·건강",
    hobby: "취미·게임",
  },
};

type Words = Record<string, readonly string[]>;

/** 전시 제목 단서 */
const EXHIBITION_TITLE: Words = {
  art: ["개인전", "초대전", "2인전", "3인전", "단체전", "회화", "조각", "화가", "미술", "아트", "art", "작가", "추상", "드로잉", "판화", "수묵", "서예", "컬렉션", "소장품"],
  photo: ["사진", "포토", "photo", "감광", "카메라"],
  craft: ["공예", "디자인", "design", "건축", "칠기", "옻", "자수", "목공", "도자", "가구", "화장문화"],
  experience: ["미디어아트", "몰입형", "인터랙티브", "체험", "키즈", "어린이", "게임", "웹툰", "캐릭터", "애니메이션"],
  history: ["역사", "유물", "문화유산", "고대", "의궤", "이집트", "미라", "대동여지도", "조선", "고려", "왕실", "독립", "과학", "민속", "아리랑", "외규장각"],
};

/** 전시 장소 단서 (제목에 단서가 없을 때만 씀: 국립중앙박물관의 미술 특별전처럼 제목이 장소보다 정확함) */
const EXHIBITION_PLACE: Words = {
  art: ["미술관", "갤러리", "gallery", "아트센터", "아트스페이스", "아트코드", "뮤지엄헤드", "omg seoul", "아카이브", "스페이스"],
  craft: ["공예박물관"],
  history: ["국립중앙박물관", "고궁박물관", "민속박물관", "역사박물관", "경찰박물관", "우리소리박물관", "과학관", "국립중앙도서관", "화장박물관"],
};

/** 박람회 제목 단서 */
const FAIR_TITLE: Words = {
  art: ["일러스트", "아트", "조각", "그림", "작가"],
  living: ["리빙", "인테리어", "가구", "하우징", "조경", "정원", "크래프트"],
  food: ["커피", "맥주", "드링크", "와인", "푸드", "비건", "티&", "디저트", "베이커리"],
  family: ["베이비", "맘스", "육아", "키즈", "반려", "펫", "웨딩"],
  beauty: ["뷰티", "코스메", "건강", "헬스"],
  hobby: ["골프", "캠핑", "낚시", "게임", "코믹", "피규어", "자전거", "레저"],
};

/** 단서가 나온 분류 모두 (더 긴 단서 안에 든 짧은 단서는 버림: "미디어아트"의 "아트") */
function matchAll(text: string, words: Words): string[] {
  const hits = Object.entries(words).map(([genre, ws]) => ({ genre, hints: found(text, ws) }));
  const all = hits.flatMap((h) => h.hints);
  const inLonger = (w: string) => all.some((o) => o.length > w.length && o.includes(w));
  return hits.filter((h) => h.hints.some((w) => !inLonger(w))).map((h) => h.genre);
}

/**
 * 행사 → 관심 분류 (순서는 EVENT_GENRES 순서).
 * place: 주소·장소 이름 (전시만 씀)
 */
export function eventGenres(category: EventCategory, title: string, place = ""): EventGenre[] {
  const t = title.toLowerCase();
  let genres: string[];
  if (category === "popup") genres = popupGenres(title).map((g) => g.genre);
  else if (category === "fair") genres = matchAll(t, FAIR_TITLE);
  else {
    genres = matchAll(t, EXHIBITION_TITLE);
    if (genres.length === 0) genres = matchAll(`${place} ${title}`.toLowerCase(), EXHIBITION_PLACE);
  }
  const order: readonly string[] = EVENT_GENRES[category];
  return order.filter((g) => genres.includes(g)) as EventGenre[];
}

/** 그 종류에 있는 분류만 남김 (종류를 바꾼 행사, 예전 값) */
export function validGenres(category: EventCategory, genres: readonly unknown[]): EventGenre[] {
  const order: readonly string[] = EVENT_GENRES[category];
  return order.filter((g) => genres.includes(g)) as EventGenre[];
}
