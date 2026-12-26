import {
  collection,
  getCountFromServer,
  getDocs,
  getFirestore,
  limit,
  orderBy,
  query,
  startAfter,
  where,
  type QueryConstraint,
  type QueryDocumentSnapshot,
  type Timestamp,
} from "firebase/firestore";
import { getFunctions, httpsCallable } from "firebase/functions";
import type { EventCategory, EventStatus } from "@shared/event-schema";
import { FUNCTIONS_REGION, getFirebaseApp } from "./firebase";

/** 목록 한 줄에 필요한 필드만 (db.md 2-1) */
export type EventRow = {
  id: string;
  title: string;
  brand?: string;
  category: EventCategory;
  region: string;
  startDate: string;
  endDate: string;
  imageUrl?: string;
  source: string;
  status: EventStatus;
  updatedAt?: Date;
  searchTokens: string[];
  /** 관심 분류 (2026-12-26). 저장된 적 없으면 undefined */
  genres?: string[];
};

export const STATUS_LABELS: Record<EventStatus, string> = {
  published: "공개",
  hidden: "숨김",
  deleted: "삭제",
};

export type EventFilters = {
  status: EventStatus;
  category: "" | EventCategory;
  region: string; // "" = 전체
};

export const PAGE_SIZE = 30;

function toRow(snap: QueryDocumentSnapshot): EventRow {
  const d = snap.data();
  return {
    id: snap.id,
    title: d.title ?? "(제목 없음)",
    brand: d.brand,
    category: d.category,
    region: d.region,
    startDate: d.startDate,
    endDate: d.endDate,
    imageUrl: d.imageUrl,
    genres: Array.isArray(d.genres) ? d.genres : undefined,
    source: d.source ?? "manual",
    status: d.status,
    updatedAt: (d.updatedAt as Timestamp | undefined)?.toDate(),
    searchTokens: d.searchTokens ?? [],
  };
}

export type EventPage = { rows: EventRow[]; cursor: QueryDocumentSnapshot | null };

function filterConstraints(filters: EventFilters): QueryConstraint[] {
  const constraints: QueryConstraint[] = [where("status", "==", filters.status)];
  if (filters.category) constraints.push(where("category", "==", filters.category));
  if (filters.region) constraints.push(where("region", "==", filters.region));
  return constraints;
}

/** 상태·종류·지역 조건에 맞는 행사 수 (서버 집계: 문서를 내려받지 않고 1,000건당 읽기 1회) */
export async function countEvents(filters: EventFilters): Promise<number> {
  const app = getFirebaseApp();
  if (!app) return 0;
  const snap = await getCountFromServer(query(collection(getFirestore(app), "events"), ...filterConstraints(filters)));
  return snap.data().count;
}

/**
 * 상태·종류·지역으로 거른 행사를 최근 수정순으로 한 쪽씩 (firestore.indexes.json의 status+…+updatedAt 색인).
 * cursor가 null이면 더 없음.
 */
export async function fetchEventPage(
  filters: EventFilters,
  after?: QueryDocumentSnapshot | null,
): Promise<EventPage> {
  const app = getFirebaseApp();
  if (!app) return { rows: [], cursor: null };
  const constraints = filterConstraints(filters);
  constraints.push(orderBy("updatedAt", "desc"));
  if (after) constraints.push(startAfter(after));
  constraints.push(limit(PAGE_SIZE));

  const snap = await getDocs(query(collection(getFirestore(app), "events"), ...constraints));
  return {
    rows: snap.docs.map(toRow),
    cursor: snap.docs.length === PAGE_SIZE ? snap.docs[snap.docs.length - 1] : null,
  };
}

/** 서버의 searchTokens와 같은 규칙으로 검색어를 두 글자 조각으로 (functions/src/lib/event-fields.ts) */
export function queryTokens(text: string): string[] {
  const chars = Array.from(text.toLowerCase().replace(/\s+/g, ""));
  if (chars.length === 1) return chars;
  const out = new Set<string>();
  for (let i = 0; i + 1 < chars.length; i++) out.add(chars[i] + chars[i + 1]);
  return [...out];
}

export const SEARCH_LIMIT = 50;

/**
 * 행사명·브랜드 검색 (API-003과 같은 방식). 첫 조각으로 Firestore에서 찾고,
 * 나머지 조각·종류·지역은 받아 온 결과에서 거릅니다. 종료일 늦은 순.
 */
export async function searchEvents(text: string, filters: EventFilters): Promise<EventRow[]> {
  const app = getFirebaseApp();
  const tokens = queryTokens(text);
  if (!app || tokens.length === 0) return [];
  const snap = await getDocs(
    query(
      collection(getFirestore(app), "events"),
      where("searchTokens", "array-contains", tokens[0]),
      where("status", "==", filters.status),
      orderBy("endDate", "desc"),
      limit(SEARCH_LIMIT),
    ),
  );
  return snap.docs
    .map(toRow)
    .filter(
      (e) =>
        tokens.every((t) => e.searchTokens.includes(t)) &&
        (!filters.category || e.category === filters.category) &&
        (!filters.region || e.region === filters.region),
    );
}

/** ADM-02 숨김·삭제·복구. 월 묶음 재생성은 함수가 합니다. */
export async function setEventStatus(eventId: string, status: EventStatus): Promise<void> {
  const app = getFirebaseApp();
  if (!app) throw new Error("Firebase 설정이 없어요");
  const call = httpsCallable<{ eventId: string; status: EventStatus }, unknown>(
    getFunctions(app, FUNCTIONS_REGION),
    "adminSetEventStatus",
  );
  await call({ eventId, status });
}

/** 서울 기준 오늘 YYYY-MM-DD */
export function seoulToday(now = Date.now()): string {
  return new Date(now + 9 * 3600_000).toISOString().slice(0, 10);
}

/** 진행 상태: 예정 / 진행 중 / 종료 */
export function periodState(e: Pick<EventRow, "startDate" | "endDate">, today = seoulToday()) {
  if (e.endDate < today) return "ended" as const;
  if (e.startDate > today) return "upcoming" as const;
  return "ongoing" as const;
}
