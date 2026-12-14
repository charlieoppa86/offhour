import {
  collection,
  deleteField,
  doc,
  getDocs,
  getFirestore,
  limit,
  orderBy,
  query,
  serverTimestamp,
  updateDoc,
  type Timestamp,
} from "firebase/firestore";
import { getFirebaseApp } from "./firebase";

/** db.md 2-12 feedback/{autoId} — 앱 설정 "피드백 보내기"가 만들고, 관리자가 읽음 표시 (ADM-06) */
export type Feedback = {
  id: string;
  uid: string;
  text: string;
  platform: string;
  appVersion?: string;
  createdAt?: Date;
  readAt?: Date;
};

/** 한 번에 불러오는 최신 피드백 수 */
export const FEEDBACK_LIMIT = 300;

function db() {
  const app = getFirebaseApp();
  return app ? getFirestore(app) : null;
}

/** 최신순 (색인 없이 createdAt 단일 필드) */
export async function fetchFeedback(): Promise<Feedback[]> {
  const fs = db();
  if (!fs) return [];
  const snap = await getDocs(query(collection(fs, "feedback"), orderBy("createdAt", "desc"), limit(FEEDBACK_LIMIT)));
  return snap.docs.map((s) => {
    const d = s.data();
    const date = (v: unknown) => (v as Timestamp | undefined)?.toDate();
    return {
      id: s.id,
      uid: String(d.uid ?? ""),
      text: String(d.text ?? ""),
      platform: String(d.platform ?? ""),
      appVersion: typeof d.appVersion === "string" ? d.appVersion : undefined,
      createdAt: date(d.createdAt),
      readAt: date(d.readAt),
    };
  });
}

/** 읽음 표시 켜기·끄기 (규칙: 관리자는 readAt만 바꿀 수 있음) */
export async function setFeedbackRead(id: string, read: boolean): Promise<void> {
  const fs = db();
  if (!fs) throw new Error("Firebase 설정이 없어요");
  await updateDoc(doc(fs, "feedback", id), { readAt: read ? serverTimestamp() : deleteField() });
}
