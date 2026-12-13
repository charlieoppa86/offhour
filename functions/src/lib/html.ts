/**
 * HTML 엔티티 풀기. 공공 API 제목에 "&lt;"·"&ldquo;" 같은 값이 섞여 옵니다 (2026-12-14 운영 데이터에서 확인).
 * 숫자 엔티티는 모두, 이름 엔티티는 제목에 흔히 나오는 것만.
 */
const NAMED: Record<string, string> = {
  amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " ",
  ldquo: "“", rdquo: "”", lsquo: "‘", rsquo: "’", laquo: "«", raquo: "»",
  middot: "·", hellip: "…", ndash: "–", mdash: "—", bull: "•", times: "×",
  lang: "〈", rang: "〉", sim: "∼", tilde: "˜",
};

export function decodeEntities(raw: string): string {
  return raw.replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (m, e: string) => {
    if (e[0] === "#") {
      const n = e[1].toLowerCase() === "x" ? parseInt(e.slice(2), 16) : parseInt(e.slice(1), 10);
      return Number.isFinite(n) && n > 0 && n <= 0x10ffff ? String.fromCodePoint(n) : m;
    }
    return NAMED[e.toLowerCase()] ?? m;
  });
}
