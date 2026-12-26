/**
 * 팝업 후보 묶음(popupGroups)으로 새 행사 폼을 미리 채울 때 쓰는 초안 (ADM-03 → ADM-01).
 * 묶음 제목은 기사·블로그 제목이라 "[현장] 홍대에 뜬 '실버니아'! … 팝업 열기" 같은 모양이므로,
 * 따옴표 안 이름 → "팝업" 바로 앞 낱말 → 묶음 핵심 낱말 순으로 행사명 후보를 고릅니다.
 * 운영자가 확인·수정하는 초안일 뿐이라 틀릴 수 있습니다. 관리자 웹(폼)과 Cloud Functions(이미지 검색어)가 함께 씁니다.
 */

/** 장소 낱말: 행사명에서 뺌 (지역 별칭 + 자주 나오는 쇼핑몰·백화점) */
const PLACE_WORDS = new Set([
  "서울", "성수", "성수동", "성수역", "용산", "이태원", "한남", "한남동", "홍대", "홍대입구", "연남", "연남동", "합정", "망원",
  "송파", "잠실", "롯데월드", "롯데월드몰", "롯데몰", "종로", "인사동", "익선동", "삼청동", "북촌", "을지로", "명동", "충무로",
  "압구정", "압구정본점", "청담", "청담동", "신사", "신사동", "가로수길", "삼성", "삼성동", "코엑스", "강남", "강남점",
  "신세계", "신세계백화점", "롯데백화점", "현대백화점", "더현대", "더현대서울", "여의도", "ifc", "ifc몰", "IFC", "IFC몰", "아이파크몰", "스타필드", "백화점",
  "본점", "잠실점", "고속터미널", "부산", "한국",
]);

/** 이름 안에 들어갈 수는 있지만 혼자서는 이름이 못 되는 말 ("몬치치 해피 윈터", "브랜드 체험형") */
const SOFT_WORDS = new Set([
  "크리스마스", "연말", "홀리데이", "겨울", "윈터", "뷰티", "디저트", "브랜드", "체험형", "한정", "신규", "공식", "단독",
]);

/** 행사명이 될 수 없는 흔한 낱말 (이름을 모으다 만나면 멈춤) */
const GENERIC_WORDS = new Set([
  "맛집", "먹거리", "첫", "대형", "인기", "화제의", "핫한", "가볼만한", "추천", "후기", "방문", "오픈", "개최", "운영", "개최한",
  "그", "이", "새", "곳", "외", "및", "현장", "트렌드", "lab", "biz", "now", "최대", "오늘", "마감", "마지막", "기간", "일정",
  "총정리", "정리", "라인업", "후쿠오카",
]);

const QUOTE_RE = /['‘"“「『]([^'’"”」』\n]{2,24})['’"”」』]/g;
const PARTICLE_RE = /(에서|서|에|의|에도|까지|부터|으로|로)$/;

export type PopupDraft = {
  /** 행사명 초안 ("대원씨아이 슬램덩크"). "팝업스토어"는 붙이지 않음 */
  title: string;
  /** 브랜드·주최 초안. 못 찾으면 빈 문자열 */
  brand: string;
  /** 대표 이미지(로고) 검색어 */
  imageQuery: string;
};

/** 제목에서 앞 머리표·뒤 꼬리 잘라 내기: "[현장] …", "… | 운영시간 …", "…...." */
export function cleanTitle(raw: string): string {
  return raw
    .replace(/^\s*(\[[^\]]*\]|【[^】]*】|<[^>]*>)\s*/g, "")
    .replace(/^\s*(\[[^\]]*\]|【[^】]*】)\s*/g, "")
    .split(/\s[|｜]\s?|[|｜]/)[0]
    .replace(/(\.{3,}|…+)\s*$/, "")
    .trim();
}

function bare(word: string): string {
  return word.replace(/[!?,.·~:;()]+$/g, "").replace(PARTICLE_RE, "");
}

const isPlace = (w: string) => PLACE_WORDS.has(bare(w)) || PLACE_WORDS.has(w);
const isGeneric = (w: string) => GENERIC_WORDS.has(bare(w).toLowerCase());
const isSoft = (w: string) => SOFT_WORDS.has(bare(w).toLowerCase());
const isNumberish = (w: string) => /^[\d.~/월일시분년,원%]+$/.test(bare(w)) || /^\d+(주차|곳|종|건|편)$/.test(bare(w)) || /^D-\d+$/i.test(w);
/** 두 이름을 잇는 기호 ("999휴머니티 × 기묘한 이야기") */
const isJoiner = (w: string) => /^[×xX&+]$/.test(w);

/** 따옴표 안 이름. 문장(…다/…요)이나 너무 긴 말은 뺌. "팝업" 바로 앞 따옴표를 먼저 */
function quotedName(title: string): string | undefined {
  const found: { text: string; nearPopup: boolean }[] = [];
  for (const m of title.matchAll(QUOTE_RE)) {
    const text = m[1].trim();
    if (/(다|요|까|죠)[!?.]?$/.test(text) || text.split(/\s+/).length > 4) continue;
    const after = title.slice((m.index ?? 0) + m[0].length, (m.index ?? 0) + m[0].length + 8);
    found.push({ text, nearPopup: /팝업/.test(after) });
  }
  return (found.find((f) => f.nearPopup) ?? found[0])?.text;
}

/** "팝업" 바로 앞 낱말들 (장소·숫자·흔한 말은 건너뛰고 최대 3개) */
function wordsBeforePopup(title: string): string | undefined {
  const segments = title.split(/…|\.{3,}|[!?]/);
  for (const seg of segments) {
    const idx = seg.search(/팝업/);
    if (idx < 0) continue;
    const words = seg.slice(0, idx).split(/\s+/).filter(Boolean);
    const picked: string[] = [];
    let named = 0;
    // 끝에서부터 최대 5낱말: 장소·숫자·흔한 말은 건너뜀. 이름을 모으기 시작한 뒤 그런 말이나 쉼표를 만나면 멈춤.
    // 행사명이 조금 길거나 틀려도 운영자가 고치는 편이 빠르므로 넉넉하게 가져옵니다 (2026-12-14)
    for (let i = words.length - 1; i >= 0 && named < 5; i--) {
      const w = words[i];
      const endsWithComma = /[,，]$/.test(w);
      if (isJoiner(w)) {
        if (picked.length > 0) picked.unshift(w);
        continue;
      }
      if (isPlace(w) || isNumberish(w) || isGeneric(w)) {
        // 아직 "연말"처럼 흔한 말만 모았으면 버리고 계속 찾음 ("LENSME AWARDS 성수 연말 팝업")
        if (picked.every((p) => isSoft(p) || isJoiner(p))) {
          picked.length = 0;
          named = 0;
          continue;
        }
        break;
      }
      if (endsWithComma && picked.length > 0) break;
      picked.unshift(bare(w));
      named++;
      if (endsWithComma) break;
    }
    while (picked.length > 0 && isJoiner(picked[0])) picked.shift();
    // "크리스마스"·"뷰티"처럼 흔한 말뿐이면 이름이 아님
    if (picked.every((w) => isSoft(w) || isJoiner(w))) continue;
    const name = picked.join(" ").trim();
    if (name.length >= 2) return name;
  }
  return undefined;
}

/** "성수 팝업스토어 할리데이비슨 오늘 …": "팝업" 앞에 이름이 없을 때 뒤의 첫 이름 */
function wordAfterPopup(title: string): string | undefined {
  const idx = title.search(/팝업/);
  if (idx < 0) return undefined;
  const after = title.slice(idx).replace(/^팝업(스토어)?/, "").split(/[\s,·]+/).filter(Boolean);
  const next = after.find(
    (w) => !isPlace(w) && !isNumberish(w) && !isGeneric(w) && !isSoft(w) && !isJoiner(w) && /^[가-힣A-Za-z]/.test(w),
  );
  return next && bare(next).length >= 2 ? bare(next) : undefined;
}

/** 기사 제목의 "회사명, …" 머리 ("SAMG엔터, 용산 아이파크몰서 …") */
function leadingCompany(title: string): string | undefined {
  for (const seg of title.split(/…|\.{3,}/)) {
    const m = seg.trim().match(/^(?:['‘"“][^'’"”]*['’"”]\s*)?([가-힣A-Za-z0-9&]{2,12}),\s/);
    if (m && !isPlace(m[1]) && !isGeneric(m[1])) return m[1];
  }
  return undefined;
}

export function popupDraft(group: { title: string; tokens?: string[] }): PopupDraft {
  const clean = cleanTitle(group.title);
  const brand = leadingCompany(clean) ?? "";
  // "CU 딘토 위니 더 푸 | …"처럼 앞부분이 짧고 "팝업"이 없으면 그 자체가 이름
  const short = !/팝업/.test(clean) && clean.length <= 20 ? clean : undefined;
  const core =
    quotedName(clean) ??
    short ??
    wordsBeforePopup(clean) ??
    (brand || group.tokens?.find((t) => !isPlace(t) && !isGeneric(t) && !isSoft(t)) || wordAfterPopup(clean) || clean.slice(0, 20));
  // "팝업스토어"는 붙이지 않고, 이름 끝에 있으면 뗌 (2026-12-14)
  const name = core.replace(/\s*팝업(스토어)?$/, "").trim() || core;
  // 기사 머리의 회사명이 이름에 없으면 앞에 붙여 더 온전한 이름으로 ("SAMG엔터 메탈카드봇")
  const title = brand && !name.includes(brand) ? `${brand} ${name}` : name;
  return { title, brand, imageQuery: `${brand || name} 로고` };
}
