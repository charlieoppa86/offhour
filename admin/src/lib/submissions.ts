import {
  collection,
  doc,
  getDoc,
  getDocs,
  getFirestore,
  limit,
  orderBy,
  query,
  where,
  type DocumentSnapshot,
  type Timestamp,
} from "firebase/firestore";
import { getFunctions, httpsCallable } from "firebase/functions";
import type { ResolveSubmissionInput, SubmissionStatus } from "@shared/event-schema";
import { FUNCTIONS_REGION, getFirebaseApp } from "./firebase";

/** db.md 2-7 submissions/{autoId} — 앱(SCR-016)이 만들고, 관리자가 처리 (ADM-05) */
export type Submission = {
  id: string;
  title: string;
  url: string;
  /** 지역 코드, 모르면 "unknown" */
  region: string;
  status: SubmissionStatus;
  eventId?: string;
  createdAt?: Date;
  resolvedAt?: Date;
  notifiedAt?: Date;
};

export const SUBMISSION_STATUS_LABELS: Record<SubmissionStatus, string> = {
  pending: "대기",
  registered: "등록됨",
  rejected: "반려",
};

/** adminResolveSubmission 결과의 등록 알림 상태 → 관리자에게 보여 줄 말 */
export const PUSH_LABELS = {
  sent: "제보자에게 알림을 보냈어요",
  "no-device": "제보자가 알림을 허용하지 않아 알림은 보내지 않았어요",
  failed: "알림 발송에 실패했어요 (처리는 완료)",
} as const;

export const PENDING_LIMIT = 200;
export const CLOSED_LIMIT = 50;

function toSubmission(snap: DocumentSnapshot): Submission {
  const d = snap.data() ?? {};
  const date = (v: unknown) => (v as Timestamp | undefined)?.toDate();
  return {
    id: snap.id,
    title: d.title ?? "",
    url: d.url ?? "",
    region: d.region ?? "unknown",
    status: d.status,
    eventId: d.eventId,
    createdAt: date(d.createdAt),
    resolvedAt: date(d.resolvedAt),
    notifiedAt: date(d.notifiedAt),
  };
}

function db() {
  const app = getFirebaseApp();
  return app ? getFirestore(app) : null;
}

/** 대기 제보, 오래된 순 (firestore.indexes.json: status + createdAt) */
export async function fetchPendingSubmissions(): Promise<Submission[]> {
  const fs = db();
  if (!fs) return [];
  const snap = await getDocs(
    query(
      collection(fs, "submissions"),
      where("status", "==", "pending"),
      orderBy("createdAt", "asc"),
      limit(PENDING_LIMIT),
    ),
  );
  return snap.docs.map(toSubmission);
}

/** 최근 처리한 제보 (status + resolvedAt 색인) */
export async function fetchClosedSubmissions(): Promise<Submission[]> {
  const fs = db();
  if (!fs) return [];
  const snap = await getDocs(
    query(
      collection(fs, "submissions"),
      where("status", "in", ["registered", "rejected"]),
      orderBy("resolvedAt", "desc"),
      limit(CLOSED_LIMIT),
    ),
  );
  return snap.docs.map(toSubmission);
}

/** 새 행사 등록 화면에서 제보 내용을 미리 채울 때 */
export async function fetchSubmission(id: string): Promise<Submission | null> {
  const fs = db();
  if (!fs) return null;
  const snap = await getDoc(doc(fs, "submissions", id));
  return snap.exists() ? toSubmission(snap) : null;
}

export type ResolveResult = { status: "registered" | "rejected"; push?: keyof typeof PUSH_LABELS };

/** ADM-05: 상태 변경과 등록 알림은 함수만 합니다 (규칙상 앱·관리자 직접 수정 불가) */
export async function resolveSubmission(input: ResolveSubmissionInput): Promise<ResolveResult> {
  const app = getFirebaseApp();
  if (!app) throw new Error("Firebase 설정이 없어요");
  const call = httpsCallable<ResolveSubmissionInput, ResolveResult>(
    getFunctions(app, FUNCTIONS_REGION),
    "adminResolveSubmission",
  );
  return (await call(input)).data;
}

/** 링크 칸에 붙여 넣은 게 관리자 웹 행사 주소면 ID만 꺼냅니다 (…/events/edit?id=abc → abc) */
export function eventIdFrom(text: string): string {
  const t = text.trim();
  try {
    return new URL(t).searchParams.get("id") ?? t;
  } catch {
    return t;
  }
}
