import { FieldValue, getFirestore, type Firestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { onSchedule } from "firebase-functions/scheduler";
import { seoulToday } from "./seoul-events";

/**
 * FN-04 인기 순위 rankings/popular (db.md 2-14). 검색 화면(SCR-005)이 입력 전에 보여 주는
 * "지금 많이 찜한 곳"의 재료입니다.
 *
 * 찜은 사용자마다 users/{uid}/saves에 따로 있어 앱이 직접 셀 수 없으므로, 1시간마다 서버가
 * 이번 달·다음 달 월 묶음(calendars)에 있는 끝나지 않은 행사의 찜 수를 세어(count 집계, 행사당 읽기 1회)
 * 상위 행사만 문서 하나에 적습니다. 앱은 이 문서 하나만 읽습니다.
 * 덮어쓰기라 여러 번 돌아도 결과가 같아서 실행 기록(jobRuns)은 남기지 않습니다.
 */

/** 문서에 남기는 개수. 앱은 그사이 끝난 행사를 빼고 앞에서 5개만 보여 줍니다. */
export const KEEP = 10;
const CONCURRENCY = 20;

export type CalendarItem = {
  id: string;
  title: string;
  category: string;
  region: string;
  startDate: string;
  endDate: string;
  imageUrl?: string;
};

export type RankedItem = CalendarItem & { saves: number };

/** "2026-12" → "2027-01" */
export function nextMonth(month: string): string {
  const [y, m] = month.split("-").map(Number);
  return m === 12 ? `${y + 1}-01` : `${y}-${String(m + 1).padStart(2, "0")}`;
}

/** 순위 매기기: 찜 1개 이상, 끝나지 않은 행사만. 찜 많은 순 → 곧 끝나는 순 → 이름순 */
export function pickPopular(items: Iterable<CalendarItem>, counts: Map<string, number>, today: string, keep = KEEP): RankedItem[] {
  const seen = new Set<string>();
  const out: RankedItem[] = [];
  for (const it of items) {
    if (seen.has(it.id) || it.endDate < today) continue;
    seen.add(it.id);
    const saves = counts.get(it.id) ?? 0;
    if (saves > 0) out.push({ ...it, imageUrl: it.imageUrl ?? "", saves });
  }
  return out
    .sort((a, b) => b.saves - a.saves || a.endDate.localeCompare(b.endDate) || a.title.localeCompare(b.title))
    .slice(0, keep);
}

export async function rankPopularOnce(db: Firestore = getFirestore(), today = seoulToday()): Promise<{ candidates: number; ranked: number }> {
  const month = today.slice(0, 7);
  const snaps = await db.getAll(db.doc(`calendars/${month}`), db.doc(`calendars/${nextMonth(month)}`));
  const items = snaps.flatMap((s) => (s.get("items") as CalendarItem[] | undefined) ?? []);
  const candidates = [...new Map(items.filter((it) => it.endDate >= today).map((it) => [it.id, it])).values()];

  const counts = new Map<string, number>();
  for (let i = 0; i < candidates.length; i += CONCURRENCY) {
    await Promise.all(
      candidates.slice(i, i + CONCURRENCY).map(async (it) => {
        const agg = await db.collectionGroup("saves").where("eventId", "==", it.id).count().get();
        counts.set(it.id, agg.data().count);
      }),
    );
  }

  const ranked = pickPopular(candidates, counts, today);
  await db.doc("rankings/popular").set({ items: ranked, today, updatedAt: FieldValue.serverTimestamp() });
  return { candidates: candidates.length, ranked: ranked.length };
}

export const rankPopular = onSchedule(
  { schedule: "every 60 minutes", timeZone: "Asia/Seoul", retryCount: 1, timeoutSeconds: 120, memory: "256MiB" },
  async () => {
    const result = await rankPopularOnce();
    logger.info("인기 순위 갱신", result);
  },
);
