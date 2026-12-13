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
  updateDoc,
  where,
  writeBatch,
  type DocumentSnapshot,
  type Timestamp,
} from "firebase/firestore";
import { getFirebaseApp } from "./firebase";

/**
 * db.md 2-9 popupCandidates/{urlHash} — FN-02가 매주 월요일 만들고, 관리자가 처리 (ADM-03).
 * 함수 없이 Firestore를 직접 읽고 씁니다 (규칙: 관리자만 read·update).
 */
export type CandidateStatus = "new" | "registered" | "rejected" | "duplicate";
export type Channel = "naver_blog" | "naver_news" | "web";

export type Candidate = {
  id: string;
  keyword: string;
  region: string;
  title: string;
  url: string;
  channel: Channel;
  postedAt?: string;
  collectedAt?: Date;
  status: CandidateStatus;
  eventId?: string;
};

export const CHANNEL_LABELS: Record<Channel, string> = { naver_news: "뉴스", naver_blog: "블로그", web: "웹" };

/** 한 번에 불러오는 새 후보 수 (FN-02 측정: 주 약 700건) */
export const NEW_LIMIT = 1000;

function toCandidate(snap: DocumentSnapshot): Candidate {
  const d = snap.data() ?? {};
  return {
    id: snap.id,
    keyword: d.keyword ?? "",
    region: d.region ?? "",
    title: d.title ?? "",
    url: d.url ?? "",
    channel: d.channel ?? "web",
    postedAt: d.postedAt,
    collectedAt: (d.collectedAt as Timestamp | undefined)?.toDate(),
    status: d.status,
    eventId: d.eventId,
  };
}

function db() {
  const app = getFirebaseApp();
  return app ? getFirestore(app) : null;
}

/** 새 후보, 최근 수집 순 (색인: status + collectedAt 내림차순) */
export async function fetchNewCandidates(): Promise<Candidate[]> {
  const fs = db();
  if (!fs) return [];
  const snap = await getDocs(
    query(collection(fs, "popupCandidates"), where("status", "==", "new"), orderBy("collectedAt", "desc"), limit(NEW_LIMIT)),
  );
  return snap.docs.map(toCandidate);
}

export async function fetchCandidate(id: string): Promise<Candidate | null> {
  const fs = db();
  if (!fs) return null;
  const snap = await getDoc(doc(fs, "popupCandidates", id));
  return snap.exists() ? toCandidate(snap) : null;
}

/** 상태 바꾸기. 등록이면 행사 ID를 함께 */
export async function setCandidateStatus(id: string, status: Exclude<CandidateStatus, "new">, eventId?: string) {
  const fs = db();
  if (!fs) throw new Error("Firebase 설정이 없어요");
  await updateDoc(doc(fs, "popupCandidates", id), {
    status,
    reviewedAt: serverTimestamp(),
    ...(eventId ? { eventId } : {}),
  });
}

/** 여러 후보를 한 번에 (Firestore 일괄 쓰기 한도 500건씩) */
export async function setManyStatus(ids: string[], status: "rejected" | "duplicate") {
  const fs = db();
  if (!fs) throw new Error("Firebase 설정이 없어요");
  for (let i = 0; i < ids.length; i += 500) {
    const batch = writeBatch(fs);
    for (const id of ids.slice(i, i + 500)) {
      batch.update(doc(fs, "popupCandidates", id), { status, reviewedAt: serverTimestamp() });
    }
    await batch.commit();
  }
}
