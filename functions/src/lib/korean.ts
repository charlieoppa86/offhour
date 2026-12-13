/**
 * 받침에 맞는 주격 조사 "이/가". 마지막 글자가 한글이 아니면 받침을 알 수 없어 "이(가)".
 * 예: "성수 팝업" → "이", "블루보틀 카페" → "가", "POP UP" → "이(가)"
 */
export function subjectParticle(word: string): string {
  const last = word.trim().slice(-1);
  const code = last.charCodeAt(0);
  if (Number.isNaN(code) || code < 0xac00 || code > 0xd7a3) return "이(가)";
  return (code - 0xac00) % 28 === 0 ? "가" : "이";
}

/** 제보 등록 푸시 문구 (SCR-016 카피 덱): "제보하신 {행사명}이 등록됐어요" */
export function registeredMessage(title: string): string {
  return `제보하신 ${title}${subjectParticle(title)} 등록됐어요`;
}
