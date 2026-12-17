/**
 * 후보 "등록" 탭 ↔ 후보 목록 탭 알림 (2026-12-18).
 * 등록 버튼은 새 탭으로 열리므로, 등록을 마치면 같은 브라우저의 목록 탭에 알려 목록을 다시 읽고 안내를 띄웁니다.
 */
export type CandidateList = "/candidates" | "/fair-candidates";
type Message = { list: CandidateList; title: string };

const NAME = "offhour-candidate-registered";

export function announceRegistered(list: CandidateList, title: string): void {
  if (typeof BroadcastChannel === "undefined") return;
  const ch = new BroadcastChannel(NAME);
  ch.postMessage({ list, title } satisfies Message);
  ch.close();
}

/** 목록 탭에서 구독. 반환값으로 구독 해제 */
export function onRegistered(list: CandidateList, handle: (title: string) => void): () => void {
  if (typeof BroadcastChannel === "undefined") return () => {};
  const ch = new BroadcastChannel(NAME);
  ch.onmessage = (e: MessageEvent<Message>) => {
    if (e.data?.list === list) handle(e.data.title);
  };
  return () => ch.close();
}
