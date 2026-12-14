import { FieldValue, getFirestore, Timestamp, type DocumentReference } from "firebase-admin/firestore";

/**
 * 예약 작업 실행 기록 (db.md 2-10). 같은 예정 시각의 실행은 한 번만, 실패한 실행은 재시도 허용.
 *
 * Cloud Scheduler에서 "지금 실행"(수동)하면 scheduleTime이 **다음 예약 시각**으로 옵니다 (2026-12-14 확인).
 * 그대로 쓰면 다음 정기 실행이 "이미 처리함"으로 건너뛰어지므로, 예정 시각이 지금보다 10분 넘게 뒤면
 * 수동 실행으로 보고 실행 시각으로 따로 기록합니다.
 */
const TTL_DAYS = 30;
const MANUAL_GAP_MS = 10 * 60_000;

export function runId(name: string, scheduleTime: string, now = Date.now()): { id: string; manual: boolean } {
  const planned = Date.parse(scheduleTime);
  if (Number.isFinite(planned) && planned - now > MANUAL_GAP_MS) {
    return { id: `${name}_manual_${new Date(now).toISOString()}`, manual: true };
  }
  return { id: `${name}_${scheduleTime}`, manual: false };
}

/** 실행해도 되면 기록 문서, 이미 처리했거나 처리 중이면 null */
export async function startRun(name: string, scheduleTime: string): Promise<DocumentReference | null> {
  const db = getFirestore();
  const { id, manual } = runId(name, scheduleTime);
  const run = db.doc(`jobRuns/${id}`);
  const proceed = await db.runTransaction(async (tx) => {
    const prev = await tx.get(run);
    if (prev.exists && !prev.get("error")) return false;
    tx.set(run, {
      name,
      scheduledAt: Timestamp.fromDate(new Date(scheduleTime)),
      ...(manual ? { manual: true } : {}),
      startedAt: FieldValue.serverTimestamp(),
      attempts: (prev.get("attempts") ?? 0) + 1,
      expireAt: Timestamp.fromMillis(Date.now() + TTL_DAYS * 86_400_000),
    });
    return true;
  });
  return proceed ? run : null;
}
