import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { logger } from "firebase-functions";
import { HttpsError, onCall } from "firebase-functions/https";
import { resolveSubmissionSchema } from "../../../shared/event-schema";
import { requireAdmin } from "../lib/auth";
import { registeredPush } from "../lib/korean";

/** 보낼 수 없는 주소라 지워야 하는 FCM 오류 */
export const STALE_FID_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
  "messaging/invalid-argument",
]);

export type ResolveResult = {
  status: "registered" | "rejected";
  /** 등록 알림: sent 보냄 / no-device 알림을 허용하지 않았거나 주소 없음 / failed 발송 실패 */
  push?: "sent" | "no-device" | "failed";
};

/**
 * ADM-05 제보 처리 (api.md 5-2).
 * 대기 중인 제보만 처리합니다 (두 번 누르거나 두 사람이 동시에 처리해도 알림은 한 번).
 * "등록됨"이면 연결할 행사가 공개 상태여야 하고, 제보자에게 FCM 푸시를 보냅니다.
 * 푸시가 실패해도 처리 자체는 끝난 것으로 둡니다.
 */
export const adminResolveSubmission = onCall(async (request): Promise<ResolveResult> => {
  const adminUid = requireAdmin(request);
  const parsed = resolveSubmissionSchema.safeParse(request.data);
  if (!parsed.success) {
    throw new HttpsError("invalid-argument", parsed.error.issues[0]?.message ?? "요청 형식이 올바르지 않아요");
  }
  const input = parsed.data;
  const db = getFirestore();
  const ref = db.doc(`submissions/${input.submissionId}`);

  const submission = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "제보를 찾지 못했어요");
    if (snap.get("status") !== "pending") {
      throw new HttpsError("failed-precondition", "이미 처리된 제보예요");
    }
    if (input.status === "registered") {
      const event = await tx.get(db.doc(`events/${input.eventId}`));
      if (!event.exists) throw new HttpsError("not-found", "연결할 행사를 찾지 못했어요");
      if (event.get("status") !== "published") {
        throw new HttpsError("failed-precondition", "공개된 행사만 연결할 수 있어요");
      }
    }
    tx.update(ref, {
      status: input.status,
      ...(input.status === "registered" ? { eventId: input.eventId } : {}),
      resolvedAt: FieldValue.serverTimestamp(),
      resolvedBy: adminUid,
    });
    return { uid: snap.get("uid") as string, title: snap.get("title") as string };
  });

  if (input.status === "rejected") return { status: "rejected" };

  const userRef = db.doc(`users/${submission.uid}`);
  const user = (await userRef.get()).data();
  const fid = user?.fcmFid as string | undefined;
  if (!fid) return { status: "registered", push: "no-device" };

  try {
    await getMessaging().send({
      fid,
      notification: registeredPush(user?.lang, submission.title), // 받는 사람 앱 언어로
      // 알림을 누르면 열 행사 (앱: lib/features/push/push_message.dart pushLinkFrom)
      data: { type: "submission_registered", eventId: input.eventId, link: `/event/${input.eventId}` },
      // content-available: 백그라운드에서도 앱을 깨워 받은 알림함에 기록 (누르지 않고 지워도 남음, push.ts와 같음)
      apns: { payload: { aps: { sound: "default", contentAvailable: true } } },
    });
    await ref.update({ notifiedAt: FieldValue.serverTimestamp() });
    return { status: "registered", push: "sent" };
  } catch (err) {
    const code = (err as { code?: string }).code ?? "";
    logger.warn("제보 등록 알림 실패", { submissionId: input.submissionId, code });
    if (STALE_FID_CODES.has(code)) await userRef.update({ fcmFid: FieldValue.delete() });
    return { status: "registered", push: "failed" };
  }
});
