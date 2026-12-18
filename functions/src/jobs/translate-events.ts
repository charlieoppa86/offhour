import { FieldValue, getFirestore, type DocumentReference, type DocumentData } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { onSchedule } from "firebase-functions/scheduler";
import { rebuildCalendars } from "../lib/calendars";
import { searchTokens } from "../lib/event-fields";
import { googleTranslator, i18nTitles, translateMany, type I18n, type I18nManual, type Translator } from "../lib/translate";

/**
 * FN-06 행사 정보 번역 (다국어 2단계, 2026-12-18, api.md 5-1).
 * 매시간 15분: needsTranslation=true 인 행사(전시 자동 수집이 새로 만들거나 제목·운영 시간이 바뀐 것, 일괄 번역 표시)를
 * 영어·일본어·중국어 간체·번체로 번역해 i18n에 저장하고, 검색어에 번역 제목을 더하고, 바뀐 달의 월 묶음을 다시 만듭니다.
 * 관리자가 고친 언어(i18nManual)는 덮지 않습니다. 관리자 등록·수정(ADM-01)은 저장하면서 바로 번역합니다.
 */

/** 한 번에 번역할 행사 수 (나머지는 다음 실행) */
export const TRANSLATE_LIMIT = 300;

/** 번역 결과 → 저장할 필드 (번역 표시 지움, 검색어에 번역 제목 추가) */
export function translatedFields(data: DocumentData, i18n: I18n) {
  return {
    i18n,
    searchTokens: searchTokens(data.title, data.brand, ...Object.values(i18nTitles(i18n))),
    needsTranslation: FieldValue.delete(),
  };
}

/** 행사 하나를 지금 번역해 저장 (ADM-01). 실패하면 번역 표시만 남겨 예약 작업이 다시 시도 */
export async function translateNow(ref: DocumentReference, translate: Translator = googleTranslator()): Promise<boolean> {
  const snap = await ref.get();
  const data = snap.data();
  if (!data) return false;
  try {
    const got = await translateMany(
      [{ id: ref.id, src: { title: data.title, openingHours: data.openingHours }, existing: data.i18n, manual: data.i18nManual }],
      translate,
    );
    await ref.update(translatedFields(data, got.get(ref.id)!));
    return true;
  } catch (err) {
    logger.warn("행사 번역 실패, 예약 작업이 다시 시도", { id: ref.id, err: String(err) });
    await ref.update({ needsTranslation: true });
    return false;
  }
}

export async function translatePendingOnce(translate: Translator = googleTranslator()) {
  const db = getFirestore();
  const snap = await db.collection("events").where("needsTranslation", "==", true).limit(TRANSLATE_LIMIT).get();
  if (snap.empty) return { translated: 0, months: [] as string[] };
  const items = snap.docs.map((d) => ({
    id: d.id,
    src: { title: d.get("title") as string, openingHours: d.get("openingHours") as string | undefined },
    existing: d.get("i18n") as I18n | undefined,
    manual: d.get("i18nManual") as I18nManual | undefined,
  }));
  const got = await translateMany(items, translate);
  const writer = db.bulkWriter();
  const months = new Set<string>();
  for (const d of snap.docs) {
    writer.update(d.ref, translatedFields(d.data(), got.get(d.id)!));
    if (d.get("status") === "published") for (const m of (d.get("months") as string[] | undefined) ?? []) months.add(m);
  }
  await writer.close();
  if (months.size > 0) await rebuildCalendars(months);
  return { translated: snap.size, months: [...months].sort() };
}

export const translateEvents = onSchedule(
  { schedule: "15 * * * *", timeZone: "Asia/Seoul", retryCount: 1, timeoutSeconds: 300, memory: "256MiB" },
  async () => {
    const result = await translatePendingOnce();
    if (result.translated > 0) logger.info("행사 번역 완료", result);
  },
);
