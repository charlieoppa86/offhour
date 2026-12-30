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
} from "firebase/firestore";
import { popupCategory, popupGenreOf, type PopupGenre } from "@shared/candidate-categories";
import { profile, relate } from "@shared/popup-match";
import { seoulToday } from "./events";
import { getFirebaseApp } from "./firebase";

/**
 * ADM-03 팝업 후보. FN-02가 매일 아침 네이버 블로그·뉴스 글(popupCandidates)을 모아
 * 같은 팝업끼리 묶음(popupGroups, db.md 2-9·2-11)으로 만듭니다. 운영자는 묶음 단위로 판단하고,
 * 상태를 바꾸면 묶음 안의 글도 같은 상태가 됩니다. 함수 없이 Firestore를 직접 읽고 씁니다 (규칙: 관리자만).
 */
/** deleted: 운영자가 목록에서 지움. 문서는 남겨 두어 다음 수집에서 같은 글이 다시 올라오지 않음 */
export type GroupStatus = "new" | "registered" | "rejected" | "duplicate" | "deleted" | "expired";
export type Decision = "registered" | "rejected" | "duplicate" | "deleted";
export type Channel = "naver_blog" | "naver_news" | "web";

/** 값 → 그 값을 말한 글 수 */
type Votes = Record<string, number>;

export type Fact = { value: string; votes: number };

export type PopupGroup = {
  id: string;
  region: string;
  title: string;
  tokens: string[];
  /** 분류 (FN-02가 묶을 때 매김, 없으면 여기서 같은 규칙으로 매김). 운영자가 고칠 수 있음 */
  genre: PopupGenre;
  /** 분류 근거로 찾은 단어 */
  genreHints: string[];
  count: number;
  newsCount: number;
  firstPostedAt: string;
  lastPostedAt: string;
  /** 글에서 찾은 사실 정보 (가장 많이 나온 값). 공식 출처에서 확인하기 전에는 참고만 */
  facts: { start?: Fact; end?: Fact; address?: Fact; hours?: Fact };
  status: GroupStatus;
  eventId?: string;
};

export type GroupPost = {
  id: string;
  title: string;
  url: string;
  channel: Channel;
  postedAt?: string;
};

export const CHANNEL_LABELS: Record<Channel, string> = { naver_news: "뉴스", naver_blog: "블로그", web: "웹" };

/** 한 번에 불러오는 새 묶음 수 (2026-12-14 측정: 2주 후보 846건 → 묶음 321개) */
export const NEW_LIMIT = 1000;

/** 가장 많은 글이 말한 값 (같으면 먼저 나온 값) */
export function topFact(votes: Votes | undefined): Fact | undefined {
  const best = Object.entries(votes ?? {}).sort((a, b) => b[1] - a[1])[0];
  return best ? { value: best[0], votes: best[1] } : undefined;
}

function toGroup(snap: DocumentSnapshot): PopupGroup {
  const d = snap.data() ?? {};
  const v = d.votes ?? {};
  const title: string = d.title ?? "";
  const tokens: string[] = d.tokens ?? [];
  const genre = popupGenreOf(d.genre, title, tokens);
  return {
    id: snap.id,
    region: d.region ?? "",
    title,
    tokens,
    genre,
    genreHints: d.genre === genre ? (d.genreHints ?? []) : popupCategory(title, tokens).hints,
    count: d.count ?? 0,
    newsCount: d.newsCount ?? 0,
    firstPostedAt: d.firstPostedAt ?? "",
    lastPostedAt: d.lastPostedAt ?? "",
    facts: { start: topFact(v.start), end: topFact(v.end), address: topFact(v.address), hours: topFact(v.hours) },
    status: d.status,
    eventId: d.eventId,
  };
}

function db() {
  const app = getFirebaseApp();
  return app ? getFirestore(app) : null;
}

/**
 * 처리할 묶음, 최근 글 순 (색인: status + lastPostedAt 내림차순).
 * 글에서 찾은 끝나는 날이 지난 묶음은 빼고 돌려줍니다 (FN-02가 매주 expired로 바꿔 다음부터는 읽지도 않음).
 * 그중 확실히 끝난 묶음(certainlyEnded)은 읽을 때마다 "deleted"로 바꿔 목록에서 아예 지웁니다
 * (2026-12-21 운영자 결정). 지운 수는 purged로 돌려줍니다.
 * loaded는 끝난 묶음까지 센 수입니다 (불러온 수가 한도에 닿았는지 알려면 필요).
 */
export async function fetchNewGroups(
  today = seoulToday(),
): Promise<{ items: PopupGroup[]; loaded: number; purged: number }> {
  const fs = db();
  if (!fs) return { items: [], loaded: 0, purged: 0 };
  const snap = await getDocs(
    query(collection(fs, "popupGroups"), where("status", "==", "new"), orderBy("lastPostedAt", "desc"), limit(NEW_LIMIT)),
  );
  const ended = snap.docs.filter((d) => certainlyEnded(d.data()?.votes?.end, today)).map((d) => d.id);
  if (ended.length > 0) await decideGroups(ended, "deleted");
  const items = snap.docs.filter((d) => !ended.includes(d.id)).map(toGroup).filter((g) => !looksEnded(g, today));
  return { items, loaded: snap.size, purged: ended.length };
}

/**
 * 확실히 끝난 묶음: 글에서 찾은 끝나는 날이 하나 이상 있고, 그 날들이 모두 오늘 전.
 * 한 글이라도 오늘이나 그 뒤에 끝난다고 하면 지우지 않습니다 (looksEnded처럼 숨기기만 함).
 */
export function certainlyEnded(endVotes: Votes | undefined, today = seoulToday()): boolean {
  const ends = Object.keys(endVotes ?? {});
  return ends.length > 0 && ends.every((d) => d < today);
}

export async function fetchGroup(id: string): Promise<PopupGroup | null> {
  const fs = db();
  if (!fs) return null;
  const snap = await getDoc(doc(fs, "popupGroups", id));
  return snap.exists() ? toGroup(snap) : null;
}

/** 묶음 안의 글, 최근 게시일 순 */
export async function fetchGroupPosts(groupId: string): Promise<GroupPost[]> {
  const fs = db();
  if (!fs) return [];
  const snap = await getDocs(query(collection(fs, "popupCandidates"), where("groupId", "==", groupId)));
  return snap.docs
    .map((d) => {
      const x = d.data();
      return { id: d.id, title: x.title ?? "", url: x.url ?? "", channel: x.channel ?? "web", postedAt: x.postedAt };
    })
    .sort((a, b) => (b.postedAt ?? "").localeCompare(a.postedAt ?? ""));
}

/** 묶음과 그 안의 글을 한 번에 같은 상태로 (등록이면 행사 ID도). Firestore 일괄 쓰기 한도 500건씩 */
export async function decideGroups(ids: string[], status: Decision, eventId?: string) {
  const fs = db();
  if (!fs) throw new Error("Firebase 설정이 없어요");
  const change = { status, reviewedAt: serverTimestamp(), ...(eventId ? { eventId } : {}) };
  const refs = [];
  for (const id of ids) {
    refs.push(doc(fs, "popupGroups", id));
    const posts = await getDocs(query(collection(fs, "popupCandidates"), where("groupId", "==", id)));
    refs.push(...posts.docs.map((d) => d.ref));
  }
  for (let i = 0; i < refs.length; i += 500) {
    const batch = writeBatch(fs);
    for (const ref of refs.slice(i, i + 500)) batch.update(ref, change);
    await batch.commit();
  }
}

/** 묶음 분류를 운영자가 고침 (다음 수집에서도 그대로 둠) */
export async function setGroupGenre(id: string, genre: PopupGenre) {
  const fs = db();
  if (!fs) throw new Error("Firebase 설정이 없어요");
  await updateDoc(doc(fs, "popupGroups", id), { genre, genreManual: true });
}

/** 글에서 찾은 끝나는 날이 지났으면 끝난 것 같은 묶음 */
export const looksEnded = (g: PopupGroup, today = seoulToday()) => !!g.facts.end && g.facts.end.value < today;

/** 목록 순서: 글이 많은 순(많이 이야기되는 팝업 먼저) → 최근 글 순 */
export function sortGroups(groups: PopupGroup[]): PopupGroup[] {
  return [...groups].sort((a, b) => b.count - a.count || b.lastPostedAt.localeCompare(a.lastPostedAt));
}

/**
 * 비슷한 후보: 지역과 팝업명은 맞지만 주소가 다르거나 기간이 겹치지 않아 자동으로 묶지 않은 묶음 (shared/popup-match.ts).
 * 묶음 ID → 비슷한 묶음들
 */
export function similarGroups(groups: PopupGroup[]): Map<string, PopupGroup[]> {
  const votes = (f: Fact | undefined): Votes => (f ? { [f.value]: f.votes } : {});
  const list = groups.map((g) => ({
    g,
    p: profile({ ...g, votes: { start: votes(g.facts.start), end: votes(g.facts.end), address: votes(g.facts.address) } }),
  }));
  const out = new Map<string, PopupGroup[]>();
  const add = (id: string, g: PopupGroup) => out.set(id, [...(out.get(id) ?? []), g]);
  for (let i = 0; i < list.length; i++) {
    for (let j = i + 1; j < list.length; j++) {
      if (relate(list[i].p, list[j].p)?.kind !== "similar") continue;
      add(list[i].g.id, list[j].g);
      add(list[j].g.id, list[i].g);
    }
  }
  return out;
}

/** "2026-12-18" → "12.18", 다른 해면 "2027.1.3" */
export function shortDate(iso: string, today = seoulToday()): string {
  const [y, m, d] = iso.split("-").map(Number);
  return y === Number(today.slice(0, 4)) ? `${m}.${d}` : `${y}.${m}.${d}`;
}
