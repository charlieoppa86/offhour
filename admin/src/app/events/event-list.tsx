"use client";

import Link from "next/link";
import { EVENT_GENRE_LABELS } from "@shared/event-genres";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { useCallback, useEffect, useState, type ReactNode } from "react";
import type { QueryDocumentSnapshot } from "firebase/firestore";
import { EVENT_CATEGORIES, EVENT_STATUSES, type EventCategory, type EventStatus } from "@shared/event-schema";
import {
  countEvents,
  fetchEventPage,
  periodState,
  searchEvents,
  seoulToday,
  setEventStatus,
  STATUS_LABELS,
  SEARCH_LIMIT,
  type EventFilters,
  type EventRow,
} from "@/lib/events";
import { CATEGORIES, REGIONS } from "@/lib/regions";

const REGION_NAMES = Object.fromEntries(REGIONS.map((r) => [r.code, r.name]));
const CATEGORY_NAMES = Object.fromEntries(CATEGORIES.map((c) => [c.code, c.name]));

const selectClass =
  "h-10 rounded-xl border border-line bg-surface2 px-3 text-sm text-text1 outline-none focus:border-primary";

function readFilters(params: URLSearchParams): EventFilters & { q: string } {
  const status = params.get("status");
  const category = params.get("category");
  return {
    status: EVENT_STATUSES.includes(status as EventStatus) ? (status as EventStatus) : "published",
    category: (EVENT_CATEGORIES as readonly string[]).includes(category ?? "") ? (category as EventCategory) : "",
    region: REGION_NAMES[params.get("region") ?? ""] ? params.get("region")! : "",
    q: params.get("q") ?? "",
  };
}

type Loaded =
  | { kind: "error"; text: string }
  | { kind: "ready"; rows: EventRow[]; cursor: QueryDocumentSnapshot | null; searched: boolean };
type ListState = { kind: "loading" } | Loaded;

export function EventList() {
  const params = useSearchParams();
  const router = useRouter();
  const pathname = usePathname();
  const filters = readFilters(params);
  const { status, category, region, q } = filters;

  // 결과를 요청 키와 함께 저장 → 키가 바뀌면 곧바로 "불러오는 중" (effect 안에서 setState 하지 않음)
  const [reload, setReload] = useState(0);
  const key = `${status}|${category}|${region}|${q}|${reload}`;
  const [result, setResult] = useState<{ key: string; list: Loaded } | null>(null);
  const list: ListState = result?.key === key ? result.list : { kind: "loading" };
  const setList = (fn: (l: Loaded) => Loaded) =>
    setResult((r) => (r ? { ...r, list: fn(r.list) } : r));
  // 총 행사 수 (상태·종류·지역 조건, 검색어와 무관). 목록과 같은 키로 따로 받음
  const countKey = `${status}|${category}|${region}|${reload}`;
  const [counted, setCounted] = useState<{ key: string; count: number | null } | null>(null);
  const total = counted?.key === countKey ? counted.count : undefined; // undefined = 세는 중, null = 실패
  const [loadingMore, setLoadingMore] = useState(false);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);

  /** 필터는 주소에 둡니다 → 수정 화면에서 뒤로 와도 그대로 */
  const update = useCallback(
    (patch: Partial<EventFilters & { q: string }>) => {
      const next = new URLSearchParams(params.toString());
      for (const [k, v] of Object.entries(patch)) {
        if (v && !(k === "status" && v === "published")) next.set(k, v);
        else next.delete(k);
      }
      const qs = next.toString();
      router.replace(qs ? `${pathname}?${qs}` : pathname, { scroll: false });
    },
    [params, pathname, router],
  );

  useEffect(() => {
    let cancelled = false;
    const f = { status, category, region };
    const load = q.trim()
      ? searchEvents(q, f).then((rows) => ({ rows, cursor: null, searched: true }))
      : fetchEventPage(f).then((p) => ({ ...p, searched: false }));
    load
      .then((r) => !cancelled && setResult({ key, list: { kind: "ready", ...r } }))
      .catch((err: Error) => !cancelled && setResult({ key, list: { kind: "error", text: err.message } }));
    return () => {
      cancelled = true;
    };
  }, [key, status, category, region, q]);

  useEffect(() => {
    let cancelled = false;
    countEvents({ status, category, region })
      .then((count) => !cancelled && setCounted({ key: countKey, count }))
      .catch(() => !cancelled && setCounted({ key: countKey, count: null }));
    return () => {
      cancelled = true;
    };
  }, [countKey, status, category, region]);

  async function loadMore() {
    if (list.kind !== "ready" || !list.cursor) return;
    setLoadingMore(true);
    try {
      const page = await fetchEventPage({ status, category, region }, list.cursor);
      setList((l) => (l.kind === "ready" ? { ...l, rows: [...l.rows, ...page.rows], cursor: page.cursor } : l));
    } catch (err) {
      setToast(`더 불러오지 못했어요: ${(err as Error).message}`);
    } finally {
      setLoadingMore(false);
    }
  }

  async function changeStatus(row: EventRow, next: EventStatus) {
    const verb = { published: "공개", hidden: "숨김", deleted: "삭제" }[next];
    if (next !== "hidden" && !window.confirm(`"${row.title}" 행사를 ${verb}할까요?`)) return;
    setBusyId(row.id);
    try {
      await setEventStatus(row.id, next);
      // 지금 보는 상태 탭에서 빠집니다
      setList((l) => (l.kind === "ready" ? { ...l, rows: l.rows.filter((r) => r.id !== row.id) } : l));
      setCounted((c) => (c?.key === countKey && c.count ? { ...c, count: c.count - 1 } : c));
      setToast(`"${row.title}" → ${STATUS_LABELS[next]}`);
    } catch (err) {
      setToast(`바꾸지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusyId(null);
    }
  }

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 3000);
    return () => clearTimeout(t);
  }, [toast]);

  const today = seoulToday();
  const scope = [category && CATEGORY_NAMES[category], region && REGION_NAMES[region]].filter(Boolean).join(" · ");

  return (
    <div>
      {/* 상태 탭 */}
      <div role="tablist" className="mb-4 flex gap-1 border-b border-line">
        {EVENT_STATUSES.map((s) => (
          <button
            key={s}
            role="tab"
            aria-selected={s === status}
            onClick={() => update({ status: s })}
            className={`-mb-px border-b-2 px-4 py-2.5 text-sm font-semibold ${
              s === status ? "border-primary text-text1" : "border-transparent text-text3 hover:text-text2"
            }`}
          >
            {STATUS_LABELS[s]}
          </button>
        ))}
      </div>

      {/* 필터 */}
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <SearchBox key={q} initial={q} onSearch={(text) => update({ q: text })} />
        <select
          aria-label="종류"
          value={category}
          onChange={(e) => update({ category: e.target.value as EventFilters["category"] })}
          className={selectClass}
        >
          <option value="">모든 종류</option>
          {CATEGORIES.map((c) => (
            <option key={c.code} value={c.code}>
              {c.name}
            </option>
          ))}
        </select>
        <select
          aria-label="지역"
          value={region}
          onChange={(e) => update({ region: e.target.value })}
          className={selectClass}
        >
          <option value="">모든 지역</option>
          {REGIONS.map((r) => (
            <option key={r.code} value={r.code}>
              {r.name}
            </option>
          ))}
        </select>
      </div>

      <p className="mb-3 text-sm text-text2" aria-live="polite">
        {STATUS_LABELS[status]} 행사{scope && ` (${scope})`} 총{" "}
        <span className="font-semibold tabular-nums text-text1">
          {total === undefined ? "…" : total === null ? "?" : total.toLocaleString("ko-KR")}
        </span>
        개
        {q && list.kind === "ready" && <> · &ldquo;{q}&rdquo; 검색 결과 {list.rows.length}개</>}
      </p>

      {list.kind === "loading" && <p className="py-10 text-center text-sm text-text3">불러오는 중…</p>}
      {list.kind === "error" && (
        <div className="py-10 text-center text-sm">
          <p className="text-error">불러오지 못했어요: {list.text}</p>
          <button onClick={() => setReload((n) => n + 1)} className="mt-3 text-text2 underline">
            다시 시도
          </button>
        </div>
      )}
      {list.kind === "ready" && list.rows.length === 0 && (
        <p className="py-10 text-center text-sm text-text3">
          {q ? `"${q}"에 맞는 행사가 없어요` : `${STATUS_LABELS[status]} 상태인 행사가 없어요`}
        </p>
      )}
      {list.kind === "ready" && list.rows.length > 0 && (
        <>
          <ul className="divide-y divide-line overflow-hidden rounded-xl bg-surface1">
            {list.rows.map((row) => (
              <EventItem
                key={row.id}
                row={row}
                today={today}
                busy={busyId === row.id}
                onStatus={(s) => changeStatus(row, s)}
              />
            ))}
          </ul>
          {list.searched && list.rows.length >= SEARCH_LIMIT && (
            <p className="mt-3 text-center text-xs text-text3">
              검색 결과는 최대 {SEARCH_LIMIT}개까지 보여요. 검색어를 더 길게 써 주세요.
            </p>
          )}
          {list.cursor && (
            <button
              onClick={loadMore}
              disabled={loadingMore}
              className="mt-4 h-11 w-full rounded-xl border border-line text-sm font-semibold text-text2 disabled:opacity-50"
            >
              {loadingMore ? "불러오는 중…" : "더 보기"}
            </button>
          )}
        </>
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

/** 검색어 입력. 주소의 q가 바뀌면 key로 새로 만들어 값을 맞춥니다. */
function SearchBox({ initial, onSearch }: { initial: string; onSearch: (q: string) => void }) {
  const [text, setText] = useState(initial);
  return (
    <form
      className="flex min-w-0 flex-1 basis-60 gap-2"
      onSubmit={(e) => {
        e.preventDefault();
        onSearch(text.trim());
      }}
    >
      <input
        type="search"
        value={text}
        onChange={(e) => {
          setText(e.target.value);
          if (!e.target.value && initial) onSearch("");
        }}
        placeholder="행사명·브랜드 검색"
        aria-label="행사명·브랜드 검색"
        className={`${selectClass} min-w-0 flex-1`}
      />
      <button type="submit" className="h-10 shrink-0 rounded-xl bg-surface3 px-4 text-sm font-semibold">
        검색
      </button>
    </form>
  );
}

const PERIOD = {
  upcoming: { label: "예정", className: "text-text2" },
  ongoing: { label: "진행 중", className: "text-primary" },
  ended: { label: "종료", className: "text-text3" },
} as const;

function EventItem({ row, today, busy, onStatus }: {
  row: EventRow;
  today: string;
  busy: boolean;
  onStatus: (s: EventStatus) => void;
}) {
  const period = PERIOD[periodState(row, today)];
  const href = `/events/edit?id=${encodeURIComponent(row.id)}`;
  return (
    <li className={`flex items-center gap-3 p-3 sm:gap-4 sm:p-4 ${busy ? "opacity-50" : ""}`}>
      <Link href={href} className="flex min-w-0 flex-1 items-center gap-3 sm:gap-4">
        <div className="h-[60px] w-12 shrink-0 overflow-hidden rounded-lg bg-surface2">
          {row.imageUrl && (
            // 정적 내보내기라 next/image 최적화를 쓰지 않습니다
            // eslint-disable-next-line @next/next/no-img-element
            <img src={row.imageUrl} alt="" loading="lazy" className="h-full w-full object-cover" />
          )}
        </div>
        <div className="min-w-0">
          <p className="truncate font-semibold">{row.title}</p>
          <p className="mt-0.5 truncate text-[13px] text-text2">
            {CATEGORY_NAMES[row.category] ?? row.category} · {REGION_NAMES[row.region] ?? row.region}
            {row.brand && ` · ${row.brand}`}
          </p>
          <p className="mt-0.5 truncate text-[13px] text-text3">
            관심 분류:{" "}
            {row.genres === undefined
              ? "아직 없음"
              : row.genres.length === 0
                ? "없음 (전체에서만 보임)"
                : row.genres.map((g) => (EVENT_GENRE_LABELS[row.category] as Record<string, string>)[g] ?? g).join(", ")}
          </p>
          <p className="mt-0.5 text-[13px] tabular-nums text-text3">
            {row.startDate} ~ {row.endDate}{" "}
            <span className={`font-semibold ${period.className}`}>{period.label}</span>
            {row.source !== "manual" && <span className="ml-2 text-text3">자동 수집</span>}
          </p>
        </div>
      </Link>
      <div className="flex shrink-0 flex-col gap-1.5 sm:flex-row">
        {row.status === "published" && (
          <Action onClick={() => onStatus("hidden")} disabled={busy}>숨김</Action>
        )}
        {row.status === "hidden" && (
          <Action onClick={() => onStatus("published")} disabled={busy}>공개</Action>
        )}
        {row.status !== "deleted" ? (
          <Action onClick={() => onStatus("deleted")} disabled={busy} danger>삭제</Action>
        ) : (
          <Action onClick={() => onStatus("published")} disabled={busy}>복구</Action>
        )}
      </div>
    </li>
  );
}

function Action({ children, onClick, disabled, danger }: {
  children: ReactNode;
  onClick: () => void;
  disabled?: boolean;
  danger?: boolean;
}) {
  return (
    <button
      onClick={onClick}
      disabled={disabled}
      className={`h-9 rounded-lg border border-line px-3 text-[13px] font-semibold disabled:opacity-50 ${
        danger ? "text-error" : "text-text2"
      }`}
    >
      {children}
    </button>
  );
}
