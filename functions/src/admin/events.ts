import { FieldValue, GeoPoint, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { HttpsError, onCall } from "firebase-functions/https";
import { defineSecret } from "firebase-functions/params";
import { z } from "zod";
import { EVENT_STATUSES, eventInputSchema, i18nEditsSchema, type I18nEdits } from "../../../shared/event-schema";
import { translateNow } from "../jobs/translate-events";
import type { I18n, I18nManual } from "../lib/translate";
import { regionFromArea } from "../../../shared/region-areas";
import { requireAdmin } from "../lib/auth";
import { rebuildCalendars } from "../lib/calendars";
import { monthsBetween, searchTokens } from "../lib/event-fields";
import { geocodeAddress } from "../lib/kakao";

/** EXT-04 카카오 로컬 API 키. `firebase functions:secrets:set KAKAO_REST_KEY` */
const KAKAO_REST_KEY = defineSecret("KAKAO_REST_KEY");

const OPTIONAL_FIELDS = ["brand", "openingHours", "imageUrl", "officialUrl", "entry", "admission"] as const;

/**
 * 관리자 웹의 함수 호출 SDK는 값이 없는 칸(undefined)을 null로 바꿔 보냅니다.
 * 새 행사(eventId 없음)와 빈 선택 칸을 막지 않도록 null은 "없음"으로 받습니다 (2026-12-14 수정).
 */
export const saveRequestSchema = z.object({
  eventId: z
    .string()
    .min(1)
    .nullish()
    .transform((v) => v ?? undefined),
  event: z.record(z.string(), z.unknown()).transform((e) =>
    Object.fromEntries(Object.entries(e).map(([k, v]) => [k, v ?? ""])),
  ),
  /** 관리자가 고친 번역 (다국어 2단계). 보낸 언어만 */
  i18n: i18nEditsSchema.nullish().transform((v) => v ?? undefined),
});

/** 관리자가 고친 번역을 기존 번역·직접 고침 표시에 합침 (순수 함수, 테스트용 export) */
export function applyI18nEdits(existing: I18n = {}, manual: I18nManual = {}, edits: I18nEdits = {}) {
  const i18n: I18n = { ...existing };
  const nextManual: I18nManual = { ...manual };
  for (const [lang, edit] of Object.entries(edits) as [keyof I18n, NonNullable<I18nEdits[keyof I18nEdits]>][]) {
    if (!edit.title) {
      delete nextManual[lang]; // 비우면 다시 자동 번역
      continue;
    }
    i18n[lang] = { title: edit.title, ...(edit.openingHours ? { openingHours: edit.openingHours } : {}) };
    nextManual[lang] = true;
  }
  return { i18n, i18nManual: nextManual };
}

/**
 * ADM-01 행사 등록·수정 (api.md 5-2).
 * 입력 검증 → months·searchTokens 계산 → EXT-04 좌표·지역 확인 → 저장 → 바뀐 달의 월 묶음 재생성.
 *
 * 좌표 변환이 실패해도 저장은 합니다 (geo는 선택 필드). 지역은 관리자가 고른 값을 그대로 쓰고,
 * 주소로 정한 지역이 다르면 suggestedRegion으로 알려 줍니다 (null = 11개 지역 밖).
 */
export const adminSaveEvent = onCall({ secrets: [KAKAO_REST_KEY] }, async (request): Promise<SaveResult> => {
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
    // 관심 분류: 관리자가 폼에서 고른 값 그대로 (폼이 제목으로 미리 채움, 빈 배열 = 분류 없음)
    genres: input.genres,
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

    // 주소·지역이 그대로이고 좌표가 이미 있으면 다시 부르지 않습니다.
    const unchanged =
      snap.get("address") === input.address && snap.get("region") === input.region && snap.get("geo");
    const geo = unchanged ? ({ status: "unchanged" } as const) : await locate(input.address, input.region);

    const optional = Object.fromEntries(
      OPTIONAL_FIELDS.map((k) => [k, input[k] ?? FieldValue.delete()]),
    );
    await ref.update({
      ...computed,
      ...optional,
      ...geoField(geo, snap.get("address") !== input.address),
      ...applyI18nEdits(snap.get("i18n"), snap.get("i18nManual"), req.data.i18n),
    });
    await translateNow(ref); // 직접 고친 언어는 두고 나머지를 지금 번역 (실패하면 FN-06이 다시)
    await rebuildCalendars([...oldMonths, ...months]);
    return result(eventId, geo, input.region);
  }

  const geo = await locate(input.address, input.region);
  const optional = Object.fromEntries(
    OPTIONAL_FIELDS.filter((k) => input[k] !== undefined).map((k) => [k, input[k]]),
  );
  const ref = await db.collection("events").add({
    ...computed,
    ...optional,
    ...geoField(geo, false),
    source: "manual",
    status: "published",
    ...applyI18nEdits({}, {}, req.data.i18n),
    createdAt: FieldValue.serverTimestamp(),
  });
  await translateNow(ref);
  await rebuildCalendars(months);
  return result(ref.id, geo, input.region);
});

type Located =
  | { status: "ok"; lat: number; lng: number; region: string | null }
  | { status: "not-found" | "failed" | "no-key" | "unchanged" };

export type SaveResult = {
  eventId: string;
  /** 좌표 변환 결과 */
  geo: Located["status"];
  /** 주소로 정한 지역이 고른 지역과 다를 때만. null = 11개 지역 밖 */
  suggestedRegion?: string | null;
};

async function locate(address: string, chosenRegion: string): Promise<Located> {
  const key = KAKAO_REST_KEY.value();
  if (!key) return { status: "no-key" };
  try {
    const found = await geocodeAddress(address, key);
    if (!found) return { status: "not-found" };
    const region = regionFromArea(found.area);
    if (region !== chosenRegion) logger.info("주소 지역이 고른 지역과 달라요", { address, chosenRegion, region, area: found.area });
    return { status: "ok", lat: found.lat, lng: found.lng, region };
  } catch (err) {
    logger.warn("카카오 좌표 변환 실패", { address, err: String(err) });
    return { status: "failed" };
  }
}

/** 찾았으면 geo 저장, 주소가 바뀌었는데 못 찾았으면 예전 좌표를 지움 (다른 곳을 가리키므로). */
function geoField(geo: Located, addressChanged: boolean) {
  if (geo.status === "ok") return { geo: new GeoPoint(geo.lat, geo.lng) };
  if (addressChanged) return { geo: FieldValue.delete() };
  return {};
}

function result(eventId: string, geo: Located, chosenRegion: string): SaveResult {
  const out: SaveResult = { eventId, geo: geo.status };
  if (geo.status === "ok" && geo.region !== chosenRegion) out.suggestedRegion = geo.region;
  return out;
}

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
