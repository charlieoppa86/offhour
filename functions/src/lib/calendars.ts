import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { i18nTitles } from "./translate";

/**
 * 월 묶음 calendars/{yyyy-mm} 다시 만들기 (db.md 2-2).
 * Firestore 트리거로 돌리지 않고, FN-01 끝·ADM-01·02 직후·FN-03 안전망에서 직접 부릅니다 (api.md 5-1).
 */
export async function rebuildCalendars(months: Iterable<string>): Promise<void> {
  const db = getFirestore();
  for (const month of new Set(months)) {
    const snap = await db
      .collection("events")
      .where("months", "array-contains", month)
      .where("status", "==", "published")
      .get();

    const items = snap.docs
      .map((doc) => {
        const d = doc.data();
        return {
          id: doc.id,
          title: d.title,
          category: d.category,
          region: d.region,
          startDate: d.startDate,
          endDate: d.endDate,
          imageUrl: d.imageUrl ?? "",
          // 목록 카드 표시·필터용 (2026-12-18). 없으면 넣지 않음
          ...(d.entry ? { entry: d.entry } : {}),
          ...(d.admission ? { admission: d.admission } : {}),
          // 관심 분류 칩 (2026-12-26). 없으면 넣지 않음
          ...(Array.isArray(d.genres) && d.genres.length ? { genres: d.genres } : {}),
          // 언어별 제목 (다국어 2단계, 2026-12-18). 번역 전이면 넣지 않음 → 앱은 원문
          ...(Object.keys(i18nTitles(d.i18n)).length ? { i18n: i18nTitles(d.i18n) } : {}),
        };
      })
      .sort((a, b) => a.startDate.localeCompare(b.startDate) || a.title.localeCompare(b.title));

    await db.doc(`calendars/${month}`).set({
      month,
      items,
      count: items.length,
      version: FieldValue.increment(1),
      builtAt: FieldValue.serverTimestamp(),
    });
    logger.info("calendar rebuilt", { month, count: items.length });
  }
}
