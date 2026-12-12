import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/https";
import { z } from "zod";
import { EVENT_STATUSES, eventInputSchema } from "../../../shared/event-schema";
import { requireAdmin } from "../lib/auth";
import { rebuildCalendars } from "../lib/calendars";
import { monthsBetween, searchTokens } from "../lib/event-fields";

const OPTIONAL_FIELDS = ["brand", "openingHours", "imageUrl", "officialUrl"] as const;

const saveRequestSchema = z.object({
  eventId: z.string().min(1).optional(),
  event: z.unknown(),
});

/**
 * ADM-01 행사 등록·수정 (api.md 5-2).
 * 입력 검증 → months·searchTokens 계산 → 저장 → 바뀐 달의 월 묶음 재생성.
 * TODO(EXT-04): 카카오 로컬 API로 주소 → 좌표(geo) 변환. KAKAO_REST_KEY 발급 후 추가.
 */
export const adminSaveEvent = onCall(async (request) => {
  const uid = requireAdmin(request);

  const req = saveRequestSchema.safeParse(request.data);
  if (!req.success) throw new HttpsError("invalid-argument", "요청 형식이 올바르지 않아요");
  const parsed = eventInputSchema.safeParse(req.data.event);
  if (!parsed.success) {
    const issue = parsed.error.issues[0];
    throw new HttpsError("invalid-argument", `${issue.path.join(".")}: ${issue.message}`);
  }
  const input = parsed.data;

  const db = getFirestore();
  const months = monthsBetween(input.startDate, input.endDate);
  const computed = {
    title: input.title,
    category: input.category,
    region: input.region,
    startDate: input.startDate,
    endDate: input.endDate,
    address: input.address,
    sourceName: input.sourceName,
    months,
    searchTokens: searchTokens(input.title, input.brand),
    updatedAt: FieldValue.serverTimestamp(),
    updatedBy: uid,
  };

  const { eventId } = req.data;
  if (eventId) {
    const ref = db.doc(`events/${eventId}`);
    const snap = await ref.get();
    if (!snap.exists) throw new HttpsError("not-found", "행사를 찾지 못했어요");
    const oldMonths: string[] = snap.get("months") ?? [];

    const optional = Object.fromEntries(
      OPTIONAL_FIELDS.map((k) => [k, input[k] ?? FieldValue.delete()]),
    );
    await ref.update({ ...computed, ...optional });
    await rebuildCalendars([...oldMonths, ...months]);
    return { eventId };
  }

  const optional = Object.fromEntries(
    OPTIONAL_FIELDS.filter((k) => input[k] !== undefined).map((k) => [k, input[k]]),
  );
  const ref = await db.collection("events").add({
    ...computed,
    ...optional,
    source: "manual",
    status: "published",
    createdAt: FieldValue.serverTimestamp(),
  });
  await rebuildCalendars(months);
  return { eventId: ref.id };
});

const statusRequestSchema = z.object({
  eventId: z.string().min(1),
  status: z.enum(EVENT_STATUSES),
});

/** ADM-02 숨김·삭제·복구. 행사는 지우지 않고 status만 바꿉니다 (db.md 2-1). */
export const adminSetEventStatus = onCall(async (request) => {
  const uid = requireAdmin(request);
  const req = statusRequestSchema.safeParse(request.data);
  if (!req.success) throw new HttpsError("invalid-argument", "eventId와 status(published/hidden/deleted)가 필요해요");

  const ref = getFirestore().doc(`events/${req.data.eventId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "행사를 찾지 못했어요");

  await ref.update({
    status: req.data.status,
    updatedAt: FieldValue.serverTimestamp(),
    updatedBy: uid,
  });
  await rebuildCalendars(snap.get("months") ?? []);
  return { eventId: req.data.eventId, status: req.data.status };
});
