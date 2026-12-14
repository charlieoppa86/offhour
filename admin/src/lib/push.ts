import { getFunctions, httpsCallable } from "firebase/functions";
import type { SendPushInput, SendPushResult } from "@shared/push-schema";
import { FUNCTIONS_REGION, getFirebaseApp } from "./firebase";

export const RESULT_LABELS = {
  sent: "보냈어요",
  "no-device": "이 사용자는 알림을 허용하지 않았거나 앱에 푸시 주소가 없어요",
  stale: "이 사용자의 푸시 주소가 더 이상 유효하지 않아 지웠어요 (앱을 다시 켜면 새로 등록돼요)",
} as const;

/** ADM-10: 발송은 함수만 합니다 (FCM 서버 키는 함수에만 있음) */
export async function sendPush(input: SendPushInput): Promise<SendPushResult> {
  const app = getFirebaseApp();
  if (!app) throw new Error("Firebase 설정이 없어요");
  const call = httpsCallable<SendPushInput, SendPushResult>(getFunctions(app, FUNCTIONS_REGION), "adminSendPush");
  return (await call(input)).data;
}
