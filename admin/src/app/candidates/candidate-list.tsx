"use client";

import Link from "next/link";
import { CategorySelect } from "@/components/category-select";
import { POPUP_GENRE_LABELS, POPUP_GENRES, type PopupGenre } from "@shared/candidate-categories";
import { useRouter, useSearchParams } from "next/navigation";
import { onRegistered } from "@/lib/registered-channel";
import { useEffect, useMemo, useState, type ReactNode } from "react";
import {
  CHANNEL_LABELS,
  decideGroups,
  fetchGroupPosts,
  fetchNewGroups,
  NEW_LIMIT,
  setGroupGenre,
  shortDate,
  similarGroups,
  sortGroups,
  type Decision,
  type Fact,
  type GroupPost,
  type PopupGroup,
} from "@/lib/candidates";
import { REGIONS } from "@/lib/regions";

type Loaded =
  | { kind: "loading" }
  | { kind: "error"; text: string }
  | { kind: "ready"; items: PopupGroup[]; loaded: number };

const PAGE = 50;
const EMPTY: PopupGroup[] = [];
const regionName = (code: string) => REGIONS.find((r) => r.code === code)?.name ?? code;

/**
 * ADM-03 팝업 후보. FN-02가 매일 아침 네이버 블로그·뉴스에서 모은 글을 같은 팝업끼리 묶은 목록입니다.
 * 묶음 하나 = 팝업 하나로 보고 한 번만 판단합니다: "등록"(새 탭, 공식 출처에서 확인) / "이미 있음" / "팝업 아님".
 * 글에서 찾은 기간·주소·운영 시간은 공식 출처를 찾을 때 쓰는 단서일 뿐, 그대로 옮기지 않습니다.
 */
export function CandidateList() {
  const [reload, setReload] = useState(0);
  const [result, setResult] = useState<{ key: number; list: Loaded } | null>(null);
  const list: Loaded = result?.key === reload ? result.list : { kind: "loading" };
  const [region, setRegion] = useState("");
  const [genre, setGenre] = useState<PopupGenre | "">("");
  const [shown, setShown] = useState(PAGE);
  const [busy, setBusy] = useState<string | null>(null);
  const router = useRouter();
  const registered = useSearchParams().get("registered");
  const [toast, setToast] = useState<string | null>(() => (registered ? `"${registered}" 등록했어요` : null));

  // 등록을 마치고 돌아온 안내는 한 번만: 주소에서 ?registered= 를 지움 (새로고침해도 다시 안 뜸)
  useEffect(() => {
    if (registered) router.replace("/candidates");
  }, [registered, router]);

  useEffect(() => {
    let cancelled = false;
    fetchNewGroups()
      .then(({ items, loaded, purged }) => {
        if (cancelled) return;
        setResult({ key: reload, list: { kind: "ready", items: sortGroups(items), loaded } });
        if (purged > 0) setToast(`끝난 팝업 ${purged}개를 목록에서 삭제했어요`);
      })
      .catch((err: Error) => !cancelled && setResult({ key: reload, list: { kind: "error", text: err.message } }));
    return () => {
      cancelled = true;
    };
  }, [reload]);

  // 새 탭에서 등록을 마치면 이 목록을 다시 읽고 안내 (lib/registered-channel.ts)
  useEffect(
    () =>
      onRegistered("/candidates", (title) => {
        setToast(`"${title}" 등록했어요`);
        setReload((n) => n + 1);
      }),
    [],
  );

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 4000);
    return () => clearTimeout(t);
  }, [toast]);

  const loaded = list.kind === "ready" ? list.loaded : 0;
  const all = useMemo(
    () => (result?.key === reload && result.list.kind === "ready" ? result.list.items : EMPTY),
    [result, reload],
  );
  const similar = useMemo(() => similarGroups(all), [all]);
  const inRegion = useMemo(() => all.filter((g) => !region || g.region === region), [all, region]);
  const visible = useMemo(() => inRegion.filter((g) => !genre || g.genre === genre), [inRegion, genre]);
  const genreCounts = useMemo(
    () => Object.fromEntries(POPUP_GENRES.map((x) => [x, inRegion.filter((g) => g.genre === x).length])),
    [inRegion],
  );
  const posts = useMemo(() => visible.reduce((n, g) => n + g.count, 0), [visible]);

  const drop = (ids: string[]) =>
    setResult((r) =>
      r && r.list.kind === "ready"
        ? { ...r, list: { ...r.list, items: r.list.items.filter((x) => !ids.includes(x.id)) } }
        : r,
    );

  async function changeGenre(id: string, next: PopupGenre) {
    setBusy(id);
    try {
      await setGroupGenre(id, next);
      setResult((r) =>
        r && r.list.kind === "ready"
          ? { ...r, list: { ...r.list, items: r.list.items.map((x) => (x.id === id ? { ...x, genre: next, genreHints: [] } : x)) } }
          : r,
      );
      setToast(`분류를 ${POPUP_GENRE_LABELS[next]}(으)로 바꿨어요`);
    } catch (err) {
      setToast(`분류를 바꾸지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusy(null);
    }
  }

  async function decide(ids: string[], status: Exclude<Decision, "registered">, busyKey: string) {
    setBusy(busyKey);
    try {
      await decideGroups(ids, status);
      drop(ids);
      if (ids.length > 1) setToast(`묶음 ${ids.length}개를 팝업 아님으로 처리했어요`);
      else if (status === "deleted") setToast("목록에서 삭제했어요");
    } catch (err) {
      setToast(`처리하지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusy(null);
    }
  }

  function rejectAll() {
    if (!confirm(`지금 보이는 묶음 ${visible.length}개(글 ${posts}개)를 모두 "팝업 아님"으로 처리할까요?`)) return;
    return decide(
      visible.map((g) => g.id),
      "rejected",
      "all",
    );
  }

  const chip = (active: boolean) =>
    `h-9 rounded-lg px-3 text-[13px] font-semibold ${active ? "bg-primary text-on-primary" : "border border-line text-text2"}`;

  return (
    <div>
      <div className="mb-3 flex flex-wrap gap-1" role="tablist" aria-label="분류">
        <button role="tab" aria-selected={genre === ""} onClick={() => { setGenre(""); setShown(PAGE); }} className={chip(genre === "")}>
          전체 {inRegion.length}
        </button>
        {POPUP_GENRES.map((x) => (
          <button
            key={x}
            role="tab"
            aria-selected={genre === x}
            onClick={() => {
              setGenre(x);
              setShown(PAGE);
            }}
            className={chip(genre === x)}
          >
            {POPUP_GENRE_LABELS[x]} {genreCounts[x] ?? 0}
          </button>
        ))}
      </div>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <select
          value={region}
          onChange={(e) => {
            setRegion(e.target.value);
            setShown(PAGE);
          }}
          className="h-9 rounded-lg border border-line bg-surface2 px-2 text-[13px]"
          aria-label="지역"
        >
          <option value="">전체 지역</option>
          {REGIONS.map((r) => (
            <option key={r.code} value={r.code}>
              {r.name}
            </option>
          ))}
        </select>
        <p className="text-sm text-text2">
          팝업 {visible.length}개 · 글 {posts}개 (글 많은 순, 끝난 것 같은 팝업은 빼고 보여 주고 확실히 끝난 팝업은 삭제해요)
        </p>
        <button onClick={() => setReload((n) => n + 1)} className="px-2 text-sm text-text3 hover:text-text2">
          새로고침
        </button>
        {visible.length > 0 && (
          <button
            onClick={rejectAll}
            disabled={busy !== null}
            className="ml-auto h-9 rounded-lg border border-line px-3 text-[13px] font-semibold text-text2 disabled:opacity-50"
          >
            보이는 {visible.length}개 모두 팝업 아님
          </button>
        )}
      </div>

      {list.kind === "loading" && <p className="py-10 text-center text-sm text-text3">불러오는 중…</p>}
      {list.kind === "error" && (
        <div className="py-10 text-center text-sm">
          <p className="text-error">불러오지 못했어요: {list.text}</p>
          <button onClick={() => setReload((n) => n + 1)} className="mt-3 text-text2 underline">
            다시 시도
          </button>
        </div>
      )}
      {list.kind === "ready" && visible.length === 0 && (
        <p className="py-10 text-center text-sm text-text3">처리할 팝업 후보가 없어요. 매일 아침 8시에 새로 모여요.</p>
      )}

      {visible.length > 0 && (
        <ul className="divide-y divide-line overflow-hidden rounded-xl bg-surface1">
          {visible.slice(0, shown).map((g) => (
            <GroupItem
              key={g.id}
              group={g}
              similar={similar.get(g.id)}
              dimmed={busy === g.id || busy === "all"}
              disabled={busy !== null}
              onGenre={(next) => changeGenre(g.id, next)}
              onDecide={(status) => {
                if (status === "deleted" && !confirm(`"${g.title}" 묶음을 목록에서 삭제할까요?\n같은 팝업의 새 글도 다시 보이지 않아요.`)) return;
                return decide([g.id], status, g.id);
              }}
            />
          ))}
        </ul>
      )}
      {visible.length > shown && (
        <button
          onClick={() => setShown((n) => n + PAGE)}
          className="mt-3 w-full rounded-lg border border-line py-2 text-sm text-text2"
        >
          {visible.length - shown}개 더 보기
        </button>
      )}
      {loaded >= NEW_LIMIT && (
        <p className="mt-3 text-center text-xs text-text3">
          최근 묶음 {NEW_LIMIT}개까지만 불러왔어요. 처리하고 새로고침하면 다음 묶음이 보여요.
        </p>
      )}

      {toast && (
        <div
          role="status"
          className="fixed inset-x-4 bottom-6 z-50 mx-auto max-w-md rounded-xl bg-surface3 px-4 py-3 text-sm shadow-lg"
        >
          {toast}
        </div>
      )}
    </div>
  );
}

type Posts = { kind: "closed" } | { kind: "loading" } | { kind: "error"; text: string } | { kind: "ready"; items: GroupPost[] };

function GroupItem({
  group: g,
  similar,
  dimmed,
  disabled,
  onGenre,
  onDecide,
}: {
  group: PopupGroup;
  similar?: PopupGroup[];
  dimmed: boolean;
  disabled: boolean;
  onGenre: (genre: PopupGenre) => void;
  onDecide: (status: "rejected" | "duplicate" | "deleted") => void;
}) {
  const [posts, setPosts] = useState<Posts>({ kind: "closed" });

  function toggle() {
    if (posts.kind !== "closed") return setPosts({ kind: "closed" });
    setPosts({ kind: "loading" });
    fetchGroupPosts(g.id)
      .then((items) => setPosts({ kind: "ready", items }))
      .catch((err: Error) => setPosts({ kind: "error", text: err.message }));
  }

  return (
    <li className={`p-3 ${dimmed ? "opacity-50" : ""}`}>
      <div className="flex items-start gap-2">
        <p className="flex-1 font-semibold">{g.title}</p>
        <CategorySelect value={g.genre} options={POPUP_GENRES} labels={POPUP_GENRE_LABELS} disabled={disabled} onChange={onGenre} />
      </div>
      <p className="mt-0.5 text-[13px] text-text3">
        {regionName(g.region)} · 글 {g.count}개{g.newsCount > 0 && ` (뉴스 ${g.newsCount})`} · 최근 글 {g.lastPostedAt}
        {g.tokens.length > 0 && <> · {g.tokens.slice(0, 5).join(" ")}</>}
      </p>
      <Facts group={g} />
      {similar && (
        <p className="mt-1 text-[13px] text-text2">
          비슷한 후보 (주소나 기간이 달라 따로 뒀어요): {similar.map((x) => x.title).join(" / ")}
        </p>
      )}
      {g.genreHints.length > 0 && <p className="mt-1 text-[12px] text-text3">분류 단서: {g.genreHints.join(" ")}</p>}
      <div className="mt-2 flex flex-wrap gap-2">
        <Link
          href={`/events/new?group=${encodeURIComponent(g.id)}`}
          target="_blank"
          rel="noopener"
          className="inline-flex h-8 items-center rounded-lg bg-primary px-3 text-[13px] font-semibold text-on-primary"
        >
          등록
        </Link>
        <Action disabled={disabled} onClick={() => onDecide("duplicate")}>
          이미 있음
        </Action>
        <Action disabled={disabled} onClick={() => onDecide("rejected")}>
          팝업 아님
        </Action>
        <Action disabled={disabled} danger onClick={() => onDecide("deleted")}>
          삭제
        </Action>
        <button onClick={toggle} className="ml-auto h-8 px-2 text-[13px] text-text2 hover:underline">
          {posts.kind === "closed" ? `글 ${g.count}개 보기` : "글 접기"}
        </button>
      </div>
      {posts.kind === "loading" && <p className="mt-2 text-[13px] text-text3">글 불러오는 중…</p>}
      {posts.kind === "error" && <p className="mt-2 text-[13px] text-error">불러오지 못했어요: {posts.text}</p>}
      {posts.kind === "ready" && <PostList posts={posts.items} />}
    </li>
  );
}

const withVotes = (f: Fact | undefined, text: string) => (f ? `${text} (글 ${f.votes})` : null);

/** 글에서 찾은 기간·주소·운영 시간. 여러 글이 같은 값을 말할수록 믿을 만함 */
export function Facts({ group: g }: { group: PopupGroup }) {
  const { start, end, address, hours } = g.facts;
  const period =
    start || end
      ? withVotes(end ?? start, `${start ? shortDate(start.value) : ""}~${end ? shortDate(end.value) : ""}`)
      : null;
  const items = [
    period && `기간 ${period}`,
    withVotes(address, address?.value ?? ""),
    hours && `운영 ${withVotes(hours, hours.value)}`,
  ].filter(Boolean);
  if (items.length === 0) return null;
  return <p className="mt-1 text-[13px] text-text2">글에서 찾은 정보: {items.join(" · ")}</p>;
}

function PostList({ posts }: { posts: GroupPost[] }) {
  return (
    <ul className="mt-2 space-y-1 border-l-2 border-line pl-3">
      {posts.map((p) => (
        <li key={p.id} className="text-[13px]">
          <span className="text-text3">
            {CHANNEL_LABELS[p.channel]} · {p.postedAt ?? "날짜 모름"} ·{" "}
          </span>
          <a href={p.url} target="_blank" rel="noopener noreferrer nofollow" className="hover:text-primary hover:underline">
            {p.title}
          </a>
        </li>
      ))}
    </ul>
  );
}

function Action({
  children,
  onClick,
  disabled,
  danger,
}: {
  children: ReactNode;
  onClick: () => void;
  disabled?: boolean;
  danger?: boolean;
}) {
  return (
    <button
      onClick={onClick}
      disabled={disabled}
      className={`h-8 rounded-lg border border-line px-3 text-[13px] font-semibold disabled:opacity-50 ${
        danger ? "text-error" : "text-text2"
      }`}
    >
      {children}
    </button>
  );
}
