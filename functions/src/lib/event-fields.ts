/** 서버가 계산하는 행사 필드 (db.md 2-1, 3-1, 3-2). Firestore 없이 테스트할 수 있게 순수 함수로 둡니다. */

/** 기간이 걸친 달 목록. "2026-11-28"~"2027-01-03" → ["2026-11", "2026-12", "2027-01"] */
export function monthsBetween(startDate: string, endDate: string): string[] {
  let [y, m] = startDate.split("-").map(Number);
  const [ey, em] = endDate.split("-").map(Number);
  const out: string[] = [];
  while (y < ey || (y === ey && m <= em)) {
    out.push(`${y}-${String(m).padStart(2, "0")}`);
    m += 1;
    if (m > 12) {
      m = 1;
      y += 1;
    }
  }
  return out;
}

/**
 * 검색용 두 글자 조각. title·brand를 소문자로, 공백을 없앤 뒤 두 글자씩 자릅니다.
 * "성수 팝업" → ["성수", "수팝", "팝업"]. 한 글자뿐이면 그 글자 하나.
 */
export function searchTokens(...texts: (string | undefined)[]): string[] {
  const tokens = new Set<string>();
  for (const text of texts) {
    if (!text) continue;
    const chars = Array.from(text.toLowerCase().replace(/\s+/g, ""));
    if (chars.length === 1) tokens.add(chars[0]);
    for (let i = 0; i + 1 < chars.length; i++) tokens.add(chars[i] + chars[i + 1]);
  }
  return [...tokens];
}
