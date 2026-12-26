/**
 * 관리자 후보 분류 (2026-12-16). 서버(FN-02 팝업, FN-05 박람회)가 저장할 때 매기고, 관리자 웹은 저장된 값이 없으면
 * 같은 규칙으로 바로 매겨 보여 줍니다. 제목에 든 단어로만 나누는 첫 판단이라 운영자가 목록에서 고칠 수 있습니다.
 *
 * 단어 일부만 맞는 경우를 조심: "제조"는 "국제조각"에, "청소"는 "청소년"에 걸려서 "전자제조"·"청소위생"으로 씀.
 * 영어 단어는 앞뒤가 글자가 아닐 때만 맞춤 ("ai"가 "daily"에 걸리지 않게).
 */

// ── 공통 ─────────────────────────────────────────────

const ASCII = /^[a-z0-9&]+$/;

/** text(소문자)에 들어 있는 단어들 */
export function found(text: string, words: readonly string[]): string[] {
  return words.filter((w) =>
    ASCII.test(w) ? new RegExp(`(^|[^a-z0-9])${w.replace("&", "\\&")}($|[^a-z0-9])`).test(text) : text.includes(w),
  );
}

// ── 박람회 ───────────────────────────────────────────

export const FAIR_AUDIENCES = ["b2c", "b2b", "seminar", "education", "career", "other"] as const;
export type FairAudience = (typeof FAIR_AUDIENCES)[number];

export const FAIR_AUDIENCE_LABELS: Record<FairAudience, string> = {
  b2c: "B2C",
  b2b: "B2B",
  seminar: "세미나/학회",
  education: "교육",
  career: "취/창업",
  other: "기타",
};

/** 교육: 유학·이민·입시 (일반인 대상이지만 오프아워 대상 아님) */
const EDUCATION_WORDS = ["유학", "이민", "입시", "편입", "진학", "진로", "어학연수", "교육박람회"];
/** 취/창업 */
const CAREER_WORDS = ["창업", "프랜차이즈", "채용", "취업", "일자리", "잡페어", "job"];
/** 세미나/학회 (전시장 분류 "회의"·"Convention" 포함) */
const SEMINAR_WORDS = ["학회", "학술", "세미나", "포럼", "컨퍼런스", "콘퍼런스", "컨벤션", "심포지엄", "설명회", "보수교육", "총회"];
const SEMINAR_KINDS = ["회의", "Convention"];
/** 소비자용 단어 (2026-12-16 세 전시장 실제 일정 약 90건으로 맞춤) */
const B2C_WORDS = [
  "페어", "fair", "페스타", "festa", "페스티벌", "festival", "축제", "일러스트", "핸드메이드", "공예", "크래프트",
  "리빙", "데코", "인테리어", "가구", "웨딩", "혼수", "베이비", "맘스", "육아", "유아", "키즈", "펫", "반려", "캣",
  "커피", "카페", "맥주", "와인", "위스키", "드링크", "푸드", "디저트", "베이커리", "비건", "캠핑", "골프", "낚시",
  "레저", "아트", "미술", "조각", "조형", "굿즈", "캐릭터", "게임", "코믹", "만화", "웹툰", "애니", "문구", "뷰티",
  "패션", "주얼리", "카메라", "여행", "선물", "파충류", "공룡", "곤충", "뮤직", "음악", "클래식", "공연", "영화",
  "콘서트", "머니쇼", "재테크", "정원", "가드닝", "플라워", "건강",
];
const B2C_KINDS = ["문화행사", "Pop-up/Event"];
/** 기업·업계 대상 단어 */
const B2B_WORDS = [
  "산업", "기술", "테크", "소재", "부품", "장비", "기계", "설비", "자동화", "반도체", "세미콘", "배터리", "에너지",
  "전력", "그리드", "일렉", "환경", "물류", "유통", "공급망", "전자제조", "의료기기", "병원", "바이오", "제약", "방송",
  "조명", "보안", "시큐", "건설", "건축", "툴&", "세이프티", "청소위생", "건물관리", "주택관리", "수출", "수입",
  "이커머스", "소공인", "인공지능", "빅데이터", "로보",
];
/** 하나라도 있으면 소비자용 단어("페어" 등)와 상관없이 B2B (업계 행사) */
const B2B_ONLY_WORDS = ["호텔페어", "개원", "바이어", "b2b", "수출상담"];

export type FairCategory = { audience: FairAudience; hints: string[] };

/**
 * 순서: 교육 → 취/창업 → 세미나/학회 → 업계 행사 단어(B2B) (하나라도 있으면 그 갈래)
 * → 소비자용 단어만 있으면 B2C, 업계 단어만 있으면 B2B,
 * 둘 다 있거나 아무것도 없으면 기타. 단서(hints)는 찾은 단어 (+소비자용, -그 밖).
 */
export function fairCategory(title: string, kind?: string | null): FairCategory {
  const t = title.toLowerCase();
  const education = found(t, EDUCATION_WORDS);
  const career = found(t, CAREER_WORDS);
  const seminar = [...found(t, SEMINAR_WORDS), ...(kind && SEMINAR_KINDS.includes(kind) ? [kind] : [])];
  const b2c = [...found(t, B2C_WORDS), ...(kind && B2C_KINDS.includes(kind) ? [kind] : [])];
  const b2bOnly = found(t, B2B_ONLY_WORDS);
  const b2b = found(t, B2B_WORDS);
  const hints = [
    ...b2c.map((w) => `+${w}`),
    ...[...education, ...career, ...seminar, ...b2bOnly, ...b2b].map((w) => `-${w}`),
  ];
  if (education.length > 0) return { audience: "education", hints };
  if (career.length > 0) return { audience: "career", hints };
  if (seminar.length > 0) return { audience: "seminar", hints };
  if (b2bOnly.length > 0) return { audience: "b2b", hints };
  if (b2c.length > 0 && b2b.length === 0) return { audience: "b2c", hints };
  if (b2b.length > 0 && b2c.length === 0) return { audience: "b2b", hints };
  return { audience: "other", hints };
}

/** 저장된 값이 지금 분류에 없으면(옛 consumer·unsure·trade 등) 제목으로 다시 매김 */
export function fairAudienceOf(stored: unknown, title: string, kind?: string | null): FairCategory {
  return (FAIR_AUDIENCES as readonly unknown[]).includes(stored)
    ? { audience: stored as FairAudience, hints: [] }
    : fairCategory(title, kind);
}

// ── 팝업 ─────────────────────────────────────────────

export const POPUP_GENRES = ["fashion_beauty", "fnb", "entertainment", "living", "tech", "other"] as const;
export type PopupGenre = (typeof POPUP_GENRES)[number];

export const POPUP_GENRE_LABELS: Record<PopupGenre, string> = {
  fashion_beauty: "패션/뷰티",
  fnb: "F&B",
  entertainment: "엔터테인먼트",
  living: "리빙",
  tech: "IT/테크",
  other: "기타",
};

/** 분류별 단어. 팝업 제목은 브랜드 이름만 있는 경우가 많아 자주 나오는 브랜드도 넣음 (2026-12-16 묶음 328개로 맞춤) */
export const GENRE_WORDS: Record<Exclude<PopupGenre, "other">, readonly string[]> = {
  fashion_beauty: [
    "패션", "fashion", "beauty", "의류", "스니커즈", "운동화", "신발", "슈즈", "패딩", "다운", "니트", "아우터", "가방", "핸드백", "지갑",
    "주얼리", "쥬얼리", "액세서리", "악세서리", "아이웨어", "안경", "선글라스", "시계", "워치", "모자", "골프웨어",
    "뷰티", "화장품", "코스메틱", "스킨케어", "메이크업", "향수", "퍼퓸", "프래그런스", "네일", "헤어", "립스틱", "쿠션",
    "무신사", "29cm", "w컨셉", "에이블리", "지그재그", "올리브영", "젠틀몬스터", "탬버린즈", "딥티크", "이솝", "르라보",
    "데상트", "빈폴", "나이키", "아디다스", "뉴발란스", "아식스", "살로몬", "호카", "컨버스", "반스", "크록스", "휠라",
    "푸마", "노스페이스", "파타고니아", "아크테릭스", "코오롱", "마뗑킴", "마르디", "아더에러", "디스이즈네버댓",
    "유니클로", "자라", "탑텐", "스파오", "에잇세컨즈", "디올", "샤넬", "루이비통", "구찌", "프라다", "에르메스",
    "티파니", "까르띠에", "불가리", "판도라", "스와로브스키", "설화수", "라네즈", "이니스프리", "헤라", "에스티로더",
    "랑콤", "클리오", "롬앤", "3ce", "닥터지", "아모레", "시세이도", "키엘", "조말론", "바이레도", "논픽션",
    "부츠", "수트", "캐시미어", "아웃도어", "반지", "보석", "렌즈", "어그", "ugg", "버버리", "토리든", "골든듀", "튜더",
    "미즈노", "메종키츠네", "노컨텐츠",
    // 2026-12-26 공개 팝업 66개로 보강
    "마리떼", "폴로", "랄프로렌", "스킴스", "skims", "퍼퓨머리", "perfume", "러퓸", "반클리프", "피더린",
  ],
  fnb: [
    "카페", "cafe", "coffee", "dessert", "커피", "디저트", "베이커리", "빵", "케이크", "케잌", "쿠키", "도넛", "베이글", "푸딩", "초콜릿", "초콜렛",
    "아이스크림", "젤라또", "마카롱", "타르트", "크로플", "파블로바", "롤케이크", "샌드", "떡", "약과", "딸기", "과일",
    "와인", "맥주", "위스키", "소주", "막걸리", "하이볼", "칵테일", "사케", "전통주", "음료", "주스", "우유", "요거트",
    "라면", "과자", "스낵", "젤리", "사탕", "버거", "피자", "치킨", "떡볶이", "맛집", "식당", "레스토랑", "다이닝",
    "미식", "푸드", "먹거리", "간식", "밀키트", "편의점", "세븐일레븐", "gs25", "이마트24", "농심", "오리온", "빙그레",
    "롯데웰푸드", "하겐다즈", "스타벅스", "투썸", "배스킨", "노티드", "런던베이글", "성심당", "포동푸딩", "새들러하우스",
    "소시지", "몽블랑", "카스테라", "쇼콜라", "스모어", "수산물", "가리비", "전복", "고구마", "누텔라", "밀크", "시식",
    "콩기름", "조니워커", "피에르 에르메",
    "로얄살루트", "티라미수", "라미수", "머랭", "meringue", "strawberry", "셰프", "칸쵸", "모찌", "마르쉐",
  ],
  entertainment: [
    "캐릭터", "굿즈", "애니", "웹툰", "만화", "게임", "보드게임", "피규어", "키링", "인형", "아이돌", "응원봉", "앨범",
    "콘서트", "팬미팅", "팬심", "드라마", "영화", "개봉", "넷플릭스", "티빙", "디즈니", "마블", "픽사", "지브리",
    "산리오", "헬로키티", "쿠로미", "시나모롤", "포켓몬", "짱구", "치이카와", "카카오프렌즈", "라이언", "춘식",
    "라인프렌즈", "잔망루피", "뽀로로", "카봇", "둘리", "스누피", "미피", "레고", "가스파드", "하이브", "bts", "세븐틴",
    "뉴진스", "투바투", "블랙핑크", "에스파", "엔시티", "엔터", "유튜버", "침착맨", "스트리머", "주술회전", "하이큐",
    "원피스", "귀멸", "나루토", "건담", "코드기아스", "카드봇", "메탈카드봇", "뿔바투", "bt21", "산리오캐릭터즈",
    "뮤지컬", "시즌그리팅", "포토카드", "마스코트", "쿠지", "리락쿠마", "산엑스", "san-x", "스미코구라시", "스밋코구라시",
    "몬치치", "김햄찌", "캐릭캐릭체인지", "해리포터", "무민", "최고심", "다마고치", "앙스타", "아이엠스타", "슈가슈가룬",
    "스파이 패밀리", "실바니안", "실버니아", "스트레이 키즈", "태연", "러브 액츄얼리", "러브액츄얼리", "capcom", "캡콤",
    "몬스터헌터", "퇴마록", "할리갈리",
    "stray kids", "skzoo", "슬램덩크", "기묘한이야기", "stranger things", "아트토이", "토이", "toy", "안경만두", "꺅두기",
    "쿵야", "곰돌찡", "토끼찡", "뚱랑이", "애니메이션",
  ],
  living: [
    "리빙", "인테리어", "가구", "소파", "침대", "매트리스", "침구", "이불", "커튼", "조명", "집들이", "홈데코", "라이프스타일",
    "주방", "그릇", "식기", "머그", "캔들", "디퓨저", "향초", "생활용품", "문구", "다이어리", "플래너", "플라워", "꽃집", "꽃시장",
    "가드닝", "식물", "반려", "펫", "강아지", "고양이", "책방", "책갈피", "서점", "도서", "독서", "출판", "오늘의집", "이케아", "무인양품",
    "모던하우스", "한샘", "시몬스", "템퍼", "자라홈", "h&m홈", "모나미", "가습기", "텀블러", "잠옷", "생필품", "소품샵",
    "히프노스", "뜨개",
  ],
  tech: [
    "it", "테크", "전자", "가전", "스마트폰", "갤럭시", "아이폰", "노트북", "태블릿", "이어폰", "헤드폰", "스피커",
    "카메라", "드론", "로봇", "ai", "인공지능", "앱", "플랫폼", "vr", "xr", "메타버스", "자동차", "전기차", "ev",
    "모빌리티", "삼성전자", "lg전자", "애플", "구글", "듀오링고", "토스", "카카오뱅크", "현대차", "기아", "테슬라",
    "bmw", "벤츠", "포르쉐", "볼보", "다이슨", "소니", "닌텐도", "레노버", "키보드", "키크론", "챗gpt", "gpt",
    "시뮬레이터", "할리데이비슨",
  ],
};

export type PopupCategory = { genre: PopupGenre; hints: string[] };

/** 제목·구별 단어에서 찾은 단어가 가장 많은 분류 (같으면 위 순서로 앞선 분류). 하나도 없으면 기타 */
export function popupCategory(title: string, tokens: readonly string[] = []): PopupCategory {
  const text = [title, ...tokens].join(" ").toLowerCase();
  let best: PopupCategory = { genre: "other", hints: [] };
  for (const genre of POPUP_GENRES) {
    if (genre === "other") continue;
    const hits = found(text, GENRE_WORDS[genre]);
    if (hits.length > best.hints.length) best = { genre, hints: hits };
  }
  return best;
}

/**
 * 앱 관심 분류 칩용 (2026-12-26): 단서가 나온 분류를 모두 돌려줍니다 (여러 칩에 함께 보여도 됨, 운영자 결정).
 * 하나도 없으면 빈 배열 (앱에서는 "전체"에서만 보임).
 */
export function popupGenres(title: string, tokens: readonly string[] = []): { genre: Exclude<PopupGenre, "other">; hints: string[] }[] {
  const text = [title, ...tokens].join(" ").toLowerCase();
  const hits = POPUP_GENRES.filter((g): g is Exclude<PopupGenre, "other"> => g !== "other").map((genre) => ({
    genre,
    hints: found(text, GENRE_WORDS[genre]),
  }));
  // 더 긴 단서 안에 든 짧은 단서는 버림: "라인프렌즈"의 "렌즈", "안경만두"의 "안경"
  const all = hits.flatMap((h) => h.hints);
  const inLonger = (w: string) => all.some((o) => o.length > w.length && o.includes(w));
  return hits.map((h) => ({ ...h, hints: h.hints.filter((w) => !inLonger(w)) })).filter((h) => h.hints.length > 0);
}

/** 저장된 값이 없거나 지금 분류에 없으면 제목으로 매김 */
export function popupGenreOf(stored: unknown, title: string, tokens?: readonly string[]): PopupGenre {
  return (POPUP_GENRES as readonly unknown[]).includes(stored) ? (stored as PopupGenre) : popupCategory(title, tokens).genre;
}
