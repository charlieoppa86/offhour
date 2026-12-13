import {
  collection,
  doc,
  getDoc,
  getDocs,
  getFirestore,
  limit,
  orderBy,
  query,
  serverTimestamp,
  where,
  writeBatch,
  type QueryDocumentSnapshot,
  type Timestamp,
} from "firebase/firestore";
import type { EventStatus } from "@shared/event-schema";
import { getFirebaseApp } from "./firebase";

/** db.md 2-6 reports/{eventId}_{uid}_{yyyymmdd} — 앱(SCR-015)이 만들고, 관리자가 처리 (ADM-04) */
export type ReportReason = "period" | "place" | "hours" | "ended" | "other";
export type ReportStatus = "open" | "resolved" | "rejected";

export const REASON_LABELS: Record<ReportReason, string> = {
  period: "기간이 달라요",
  place: "장소가 달라요",
  hours: "운영 시간이 달라요",
  ended: "이미 끝났어요",
  other: "기타",
};

export const CLOSED_LABELS: Record<Exclude<ReportStatus, "open">, string> = {
  resolved: "고쳤어요",
  rejected: "문제없음",
};

export type Report = {
  id: string;
  eventId: string;
  reason: ReportReason;
  memo?: string;
  status: ReportStatus;
  createdAt?: Date;
  resolvedAt?: Date;
};

/** 앱이 사용자에게 약속한 처리 시간 ("확인 후 24시간 안에 고칠게요") */
export const PROMISE_HOURS = 24;
export const OPEN_LIMIT = 200;
export const CLOSED_LIMIT = 50;

function toReport(snap: QueryDocumentSnapshot): Report {
  const d = snap.data();
  return {
    id: snap.id,
    eventId: d.eventId,
    reason: d.reason in REASON_LABELS ? d.reason : "other",
    memo: d.memo,
    status: d.status,
    createdAt: (d.createdAt as Timestamp | undefined)?.toDate(),
    resolvedAt: (d.resolvedAt as Timestamp | undefined)?.toDate(),
  };
}

function db() {
  const app = getFirebaseApp();
  return app ? getFirestore(app) : null;
}

/** 미처리 신고, 오래된 순 (firestore.indexes.json: status + createdAt) */
export async function fetchOpenReports(): Promise<Report[]> {
  const fs = db();
  if (!fs) return [];
  const snap = await getDocs(
    query(
      collection(fs, "reports"),
      where("status", "==", "open"),
      orderBy("createdAt", "asc"),
      limit(OPEN_LIMIT),
    ),
  );
  return snap.docs.map(toReport);
}

/** 최근 처리한 신고 (status + resolvedAt 색인) */
export async function fetchClosedReports(): Promise<Report[]> {
  const fs = db();
  if (!fs) return [];
  const snap = await getDocs(
    query(
      collection(fs, "reports"),
      where("status", "in", ["resolved", "rejected"]),
      orderBy("resolvedAt", "desc"),
      limit(CLOSED_LIMIT),
    ),
  );
  return snap.docs.map(toReport);
}

/** 같은 행사에 들어온 미처리 신고 묶음. 가장 오래된 신고가 먼저 오는 묶음이 위로. */
export type ReportGroup = {
  eventId: string;
  reports: Report[];
  oldest?: Date;
  reasons: [ReportReason, number][];
  memos: string[];
};

export function groupByEvent(reports: Report[]): ReportGroup[] {
  const map = new Map<string, Report[]>();
  for (const r of reports) map.set(r.eventId, [...(map.get(r.eventId) ?? []), r]);
  const groups = [...map].map(([eventId, rs]): ReportGroup => {
    const counts = new Map<ReportReason, number>();
    for (const r of rs) counts.set(r.reason, (counts.get(r.reason) ?? 0) + 1);
    const times = rs.flatMap((r) => (r.createdAt ? [r.createdAt.getTime()] : []));
    return {
      eventId,
      reports: rs,
      oldest: times.length ? new Date(Math.min(...times)) : undefined,
      reasons: [...counts].sort((a, b) => b[1] - a[1]),
      memos: rs.flatMap((r) => (r.memo ? [r.memo] : [])),
    };
  });
  // 시각이 아직 없는(방금 들어온) 신고는 맨 아래
  return groups.sort((a, b) => (a.oldest?.getTime() ?? Infinity) - (b.oldest?.getTime() ?? Infinity));
}

/** 접수 후 지난 시간 → "3시간 전", 24시간이 지났는지 */
export function ageOf(createdAt: Date | undefined, now: Date): { text: string; overdue: boolean } {
  if (!createdAt) return { text: "방금", overdue: false };
  const hours = Math.floor((now.getTime() - createdAt.getTime()) / 3_600_000);
  const text = hours < 1 ? "1시간 안" : hours < 48 ? `${hours}시간 전` : `${Math.floor(hours / 24)}일 전`;
  return { text, overdue: hours >= PROMISE_HOURS };
}

/** 신고 목록에 보일 행사 정보. 숨김·삭제 행사도 관리자는 읽을 수 있습니다. 없으면 null. */
export type ReportedEvent = { title: string; status: EventStatus; startDate: string; endDate: string } | null;

export async function fetchReportedEvents(ids: string[]): Promise<Map<string, ReportedEvent>> {
  const fs = db();
  const out = new Map<string, ReportedEvent>();
  if (!fs) return out;
  await Promise.all(
    [...new Set(ids)].map(async (id) => {
      const snap = await getDoc(doc(fs, "events", id));
      const d = snap.data();
      out.set(
        id,
        d ? { title: d.title ?? "(제목 없음)", status: d.status, startDate: d.startDate, endDate: d.endDate } : null,
      );
    }),
  );
  return out;
}

/** 묶음의 신고를 한 번에 처리 (한 번 쓰기 = 최대 500건) */
export async function closeReports(ids: string[], status: Exclude<ReportStatus, "open">): Promise<void> {
  const fs = db();
  if (!fs) throw new Error("Firebase 설정이 없어요");
  const batch = writeBatch(fs);
  for (const id of ids) batch.update(doc(fs, "reports", id), { status, resolvedAt: serverTimestamp() });
  await batch.commit();
}
