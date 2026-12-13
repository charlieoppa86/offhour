/**
 * 출처가 달라도 같은 전시인지 판정 (EXT-01 서울시 ↔ EXT-02 문화정보 ↔ 수동 등록).
 * 두 출처는 ID 체계가 달라 제목과 구로 맞춥니다.
 *
 * 제목 비교 키: 앞에 붙은 [기관명]·(기관명) 떼기 → 한글·영문·숫자만 남기고 소문자.
 * 예) "[소마미술관] 국립현대미술관미술은행 소장품기획전 《군락: 여섯 개의 뜰》"
 *   ≈ "국립현대미술관 미술은행 소장품기획전 군락 여섯 개의 뜰"
 */

export type EventKey = { title: string; gu: string };

const MIN_PARTIAL = 8; // 한쪽이 다른 쪽을 품을 때 짧은 쪽 최소 글자 수 (너무 짧은 제목끼리 엉키지 않게)

export function titleKey(title: string): string {
  return title
    .normalize("NFC")
    .replace(/^(\s*[[(（【][^\])）】]*[\])）】])+/, "")
    .toLowerCase()
    .replace(/[^0-9a-z가-힣]/g, "");
}

/** 같은 구(둘 중 하나라도 모르면 제목만)에 제목 키가 같거나, 충분히 긴 한쪽이 다른 쪽을 품으면 같은 전시 */
export function isSameEvent(a: EventKey, b: EventKey): boolean {
  if (a.gu && b.gu && a.gu !== b.gu) return false;
  const ka = titleKey(a.title);
  const kb = titleKey(b.title);
  if (!ka || !kb) return false;
  if (ka === kb) return true;
  const [short, long] = ka.length <= kb.length ? [ka, kb] : [kb, ka];
  return short.length >= MIN_PARTIAL && long.includes(short);
}
