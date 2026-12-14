import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { getMessaging, type Message } from "firebase-admin/messaging";
import { logger } from "firebase-functions";
import { HttpsError, onCall } from "firebase-functions/https";
import {
  isAdQuietHour,
  pushText,
  sendPushSchema,
  type SendPushRequest,
  type SendPushResult,
} from "../../../shared/push-schema";
import { requireAdmin } from "../lib/auth";
import { STALE_FID_CODES } from "./submissions";

/** 앱이 만드는 Android 소식·공지 채널 (lib/features/push/push_gateway.dart `pushNewsChannelId`) */
export const NEWS_CHANNEL = "news";

/** FCM 메시지 본문 (토픽·개별 공통). 앱을 보고 있으면 앱 안 배너, 아니면 휴대폰 알림. */
export function buildMessage(input: SendPushRequest): Omit<Message, "topic" | "token" | "condition"> {
  const { title, body } = pushText(input);
  return {
    notification: { title, body },
    // 앱이 알림함에 넣고, 누르면 link 화면을 엽니다
    data: { kind: input.ad ? "ad" : "notice", ...(input.link ? { link: input.link } : {}) },
    android: { priority: "high", notification: { channelId: NEWS_CHANNEL } },
    // content-available: 백그라운드에서도 앱이 받은 알림함에 기록하도록 깨움
    apns: { payload: { aps: { sound: "default", contentAvailable: true } } },
  };
}

/**
 * ADM-10 푸시 보내기 (api.md 5-2).
 * 토픽(all 공지, region-* 관심 지역) 또는 한 사용자(users/{uid}.fcmFid)에게 보냅니다.
 * 광고성 알림은 지역 토픽에만, 서울 21시~8시에는 보내지 않습니다.
 */
export const adminSendPush = onCall(async (request): Promise<SendPushResult> => {
  const adminUid = requireAdmin(request);
  const parsed = sendPushSchema.safeParse(request.data);
  if (!parsed.success) {
    throw new HttpsError("invalid-argument", parsed.error.issues[0]?.message ?? "요청 형식이 올바르지 않아요");
  }
  const input = parsed.data;
  if (input.ad && isAdQuietHour(new Date())) {
    throw new HttpsError("failed-precondition", "광고성 알림은 밤 9시부터 아침 8시까지 보낼 수 없어요");
  }
  const message = buildMessage(input);

  if (input.target.kind === "topic") {
    const messageId = await getMessaging().send({ ...message, topic: input.target.topic });
    logger.info("토픽 푸시 발송", { by: adminUid, topic: input.target.topic, ad: input.ad, messageId });
    return { result: "sent", messageId };
  }

  const userRef = getFirestore().doc(`users/${input.target.uid}`);
  const fid = (await userRef.get()).get("fcmFid") as string | undefined;
  if (!fid) return { result: "no-device" };
  try {
    const messageId = await getMessaging().send({ ...message, fid });
    logger.info("개별 푸시 발송", { by: adminUid, uid: input.target.uid, messageId });
    return { result: "sent", messageId };
  } catch (err) {
    const code = (err as { code?: string }).code ?? "";
    if (STALE_FID_CODES.has(code)) {
      await userRef.update({ fcmFid: FieldValue.delete() });
      return { result: "stale" };
    }
    logger.error("개별 푸시 발송 실패", { uid: input.target.uid, code });
    throw new HttpsError("unavailable", "알림을 보내지 못했어요. 잠시 뒤 다시 시도해 주세요");
  }
});
