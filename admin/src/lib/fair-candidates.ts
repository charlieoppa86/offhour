import {
  collection,
  doc,
  getDoc,
  getDocs,
  getFirestore,
  query,
  serverTimestamp,
  where,
  writeBatch,
  type DocumentSnapshot,
} from "firebase/firestore";
import { emptyEventForm, type EventFormValues } from "@shared/event-schema";
import { FAIR_VENUES, fairAddress, type FairAudience, type FairVenue } from "@shared/fair-venues";
import { shortDate } from "./candidates";
import { seoulToday } from "./events";
import { getFirebaseApp } from "./firebase";

/**
 * ADM-11 박람회 후보 (2026-12-16). FN-05가 매주 월요일 코엑스·세텍·킨텍스 공식 일정에서 모은 행사(fairCandidates, db.md 2-15).
 * 운영자는 소비자용(누구나 표를 사서 들어가는) 박람회만 골라 등록합니다. 함수 없이 Firestore를 직접 읽고 씁니다 (규칙: 관리자만).
 */
/** deleted: 운영자가 목록에서 지움. 문서는 남겨 두어 다음 수집에서 다시 올라오지 않음 */
export type FairStatus = "new" | "registered" | "rejected" | "duplicate" | "deleted" | "expired";
export type FairDecision = "registered" | "rejected" | "duplicate" | "deleted";

export type FairCandidate = {
  id: string;
  venue: FairVenue;
  url: string;
  title: string;
  startDate: string;
  endDate: string;
  hall?: string;
  kind?: string;
  imageUrl?: string;
  detail: { hours?: string; fee?: string; organizer?: string; homepage?: string };
  audience: FairAudience;
  hints: string[];
  status: FairStatus;
  eventId?: string;
};

export const AUDIENCE_LABELS: Record<FairAudience, string> = {
  consumer: "소비자용 같아요",
  unsure: "확인 필요",
  trade: "대상 아닌 것 같아요",
};

const AUDIENCE_ORDER: Record<FairAudience, number> = { consumer: 0, unsure: 1, trade: 2 };

function toFair(snap: DocumentSnapshot): FairCandidate {
  const d = snap.data() ?? {};
  return {
    id: snap.id,
    venue: d.venue,
    url: d.url ?? "",
    title: d.title ?? "",
    startDate: d.startDate ?? "",
    endDate: d.endDate ?? "",
    hall: d.hall,
    kind: d.kind,
    imageUrl: d.imageUrl,
    detail: d.detail ?? {},
    audience: d.audience ?? "unsure",
    hints: d.hints ?? [],
    status: d.status,
    eventId: d.eventId,
  };
}

function db() {
  const app = getFirebaseApp();
  return app ? getFirestore(app) : null;
}

/** 처리할 후보 중 아직 끝나지 않은 것만 (색인: status + endDate). 끝난 후보는 읽지 않습니다 */
export async function fetchNewFairs(today = seoulToday()): Promise<FairCandidate[]> {
  const fs = db();
  if (!fs) return [];
  const snap = await getDocs(
    query(collection(fs, "fairCandidates"), where("status", "==", "new"), where("endDate", ">=", today)),
  );
  return snap.docs.map(toFair);
}

export async function fetchFair(id: string): Promise<FairCandidate | null> {
  const fs = db();
  if (!fs) return null;
  const snap = await getDoc(doc(fs, "fairCandidates", id));
  return snap.exists() ? toFair(snap) : null;
}

/** 후보 여러 개를 같은 상태로 (등록이면 행사 ID도). Firestore 일괄 쓰기 한도 500건씩 */
export async function decideFairs(ids: string[], status: FairDecision, eventId?: string) {
  const fs = db();
  if (!fs) throw new Error("Firebase 설정이 없어요");
  const change = { status, reviewedAt: serverTimestamp(), ...(eventId ? { eventId } : {}) };
  for (let i = 0; i < ids.length; i += 500) {
    const batch = writeBatch(fs);
    for (const id of ids.slice(i, i + 500)) batch.update(doc(fs, "fairCandidates", id), change);
    await batch.commit();
  }
}

/** 끝나지 않은 후보만, 소비자용 같아요 → 확인 필요 → 대상 아닌 것 같아요, 같은 판단 안에서는 빨리 시작하는 순 */
export function sortFairs(list: FairCandidate[], today = seoulToday()): FairCandidate[] {
  return list
    .filter((c) => c.endDate >= today)
    .sort(
      (a, b) =>
        AUDIENCE_ORDER[a.audience] - AUDIENCE_ORDER[b.audience] ||
        a.startDate.localeCompare(b.startDate) ||
        a.title.localeCompare(b.title),
    );
}

/** 앱 지역 목록에 있는 전시장인지 (킨텍스는 고양이라 지역을 추가해야 등록 가능) */
export const canRegister = (c: Pick<FairCandidate, "venue">) => FAIR_VENUES[c.venue].region !== null;

export const venueName = (venue: FairVenue) => FAIR_VENUES[venue]?.name ?? venue;

export const fairPeriod = (c: Pick<FairCandidate, "startDate" | "endDate">, today = seoulToday()) =>
  c.startDate === c.endDate
    ? shortDate(c.startDate, today)
    : `${shortDate(c.startDate, today)}~${shortDate(c.endDate, today)}`;

/** 등록 화면 초안: 전시장 공식 일정 값 그대로 (운영자가 확인·수정) */
export function fairDraft(c: FairCandidate): EventFormValues {
  const v = FAIR_VENUES[c.venue];
  return {
    ...emptyEventForm,
    title: c.title,
    brand: c.detail.organizer ?? "",
    category: "fair",
    region: v.region ?? "",
    startDate: c.startDate,
    endDate: c.endDate,
    openingHours: c.detail.hours ?? "",
    address: fairAddress(c.venue, c.hall),
    officialUrl: c.detail.homepage ?? c.url,
    sourceName: v.sourceName,
  };
}
