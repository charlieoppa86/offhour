"use client";

import Link from "next/link";
import { useEffect, useState, type ReactNode } from "react";
import { REGIONS } from "@/lib/regions";
import { ageOf } from "@/lib/reports";
import {
  CLOSED_LIMIT,
  eventIdFrom,
  fetchClosedSubmissions,
  fetchPendingSubmissions,
  PENDING_LIMIT,
  PUSH_LABELS,
  resolveSubmission,
  SUBMISSION_STATUS_LABELS,
  type Submission,
} from "@/lib/submissions";

type Tab = "pending" | "closed";
type Loaded = { kind: "error"; text: string } | { kind: "ready"; items: Submission[] };

const regionName = (code: string) => REGIONS.find((r) => r.code === code)?.name ?? "지역 모름";

/** ADM-05 제보 처리. 새 행사로 등록하거나, 이미 있는 행사에 연결하거나, 반려합니다. */
export function SubmissionList() {
  const [tab, setTab] = useState<Tab>("pending");
  const [reload, setReload] = useState(0);
  const key = `${tab}|${reload}`;
  // 결과를 요청 키와 함께 저장 → 키가 바뀌면 곧바로 "불러오는 중" (effect 안에서 setState 하지 않음)
  const [result, setResult] = useState<{ key: string; list: Loaded } | null>(null);
  const list = result?.key === key ? result.list : ({ kind: "loading" } as const);
  const [busy, setBusy] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    (tab === "pending" ? fetchPendingSubmissions() : fetchClosedSubmissions())
      .then((items) => !cancelled && setResult({ key, list: { kind: "ready", items } }))
      .catch((err: Error) => !cancelled && setResult({ key, list: { kind: "error", text: err.message } }));
    return () => {
      cancelled = true;
    };
  }, [key, tab]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 4000);
    return () => clearTimeout(t);
  }, [toast]);

  async function resolve(s: Submission, eventId: string | null) {
    setBusy(s.id);
    try {
      const res = await resolveSubmission(
        eventId ? { submissionId: s.id, status: "registered", eventId } : { submissionId: s.id, status: "rejected" },
      );
      // 대기 목록에서 빠집니다
      setResult((r) =>
        r && r.list.kind === "ready"
          ? { ...r, list: { ...r.list, items: r.list.items.filter((x) => x.id !== s.id) } }
          : r,
      );
      setToast(
        res.status === "registered"
          ? `"${s.title}" 등록됨 · ${PUSH_LABELS[res.push ?? "no-device"]}`
          : `"${s.title}" 반려`,
      );
    } catch (err) {
      setToast(`처리하지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusy(null);
    }
  }

  return (
    <div>
      <div role="tablist" className="mb-4 flex gap-1 border-b border-line">
        {(
          [
            ["pending", "대기"],
            ["closed", "처리됨"],
          ] as const
        ).map(([t, label]) => (
          <button
            key={t}
            role="tab"
            aria-selected={t === tab}
            onClick={() => setTab(t)}
            className={`-mb-px border-b-2 px-4 py-2.5 text-sm font-semibold ${
              t === tab ? "border-primary text-text1" : "border-transparent text-text3 hover:text-text2"
            }`}
          >
            {label}
          </button>
        ))}
        <button
          onClick={() => setReload((n) => n + 1)}
          className="ml-auto px-3 text-sm text-text3 hover:text-text2"
        >
          새로고침
        </button>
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
      {list.kind === "ready" && tab === "pending" && (
        <PendingList items={list.items} busy={busy} onResolve={resolve} />
      )}
      {list.kind === "ready" && tab === "closed" && <ClosedList items={list.items} />}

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

function PendingList({ items, busy, onResolve }: {
  items: Submission[];
  busy: string | null;
  onResolve: (s: Submission, eventId: string | null) => void;
}) {
  // "이미 있는 행사"를 연 제보 ID와 입력값
  const [linking, setLinking] = useState<{ id: string; value: string } | null>(null);

  if (items.length === 0) {
    return <p className="py-10 text-center text-sm text-text3">대기 중인 제보가 없어요</p>;
  }
  const now = new Date();
  return (
    <>
      <p className="mb-3 text-sm text-text2">제보 {items.length}건 (오래된 순)</p>
      <ul className="space-y-3">
        {items.map((s) => {
          const isBusy = busy === s.id;
          const isLinking = linking?.id === s.id;
          return (
            <li key={s.id} className={`rounded-xl bg-surface1 p-4 ${isBusy ? "opacity-50" : ""}`}>
              <div className="flex flex-wrap items-start justify-between gap-2">
                <div className="min-w-0">
                  <p className="font-semibold">{s.title}</p>
                  <a
                    href={s.url}
                    target="_blank"
                    rel="noopener noreferrer nofollow"
                    className="mt-0.5 block truncate text-[13px] text-primary underline"
                  >
                    {s.url}
                  </a>
                </div>
                <p className="shrink-0 text-[13px] text-text3">
                  {regionName(s.region)} · {ageOf(s.createdAt, now).text}
                </p>
              </div>

              <div className="mt-4 flex flex-wrap gap-2">
                <Link
                  href={`/events/new?submission=${encodeURIComponent(s.id)}`}
                  className="inline-flex h-9 items-center rounded-lg bg-primary px-3 text-[13px] font-semibold text-on-primary"
                >
                  새 행사로 등록
                </Link>
                <Action disabled={isBusy} onClick={() => setLinking(isLinking ? null : { id: s.id, value: "" })}>
                  이미 있는 행사
                </Action>
                <Action
                  disabled={isBusy}
                  onClick={() => {
                    if (confirm(`"${s.title}" 제보를 반려할까요? 제보자에게 알림은 가지 않아요.`)) onResolve(s, null);
                  }}
                >
                  반려
                </Action>
              </div>

              {isLinking && (
                <form
                  className="mt-3 flex gap-2"
                  onSubmit={(e) => {
                    e.preventDefault();
                    const id = eventIdFrom(linking.value);
                    if (id) onResolve(s, id);
                  }}
                >
                  <input
                    autoFocus
                    value={linking.value}
                    onChange={(e) => setLinking({ id: s.id, value: e.target.value })}
                    placeholder="행사 ID 또는 행사 수정 화면 주소"
                    className="h-9 min-w-0 flex-1 rounded-lg border border-line bg-surface2 px-3 text-[13px] outline-none focus:border-primary"
                  />
                  <button
                    type="submit"
                    disabled={isBusy || !linking.value.trim()}
                    className="h-9 rounded-lg bg-primary px-3 text-[13px] font-semibold text-on-primary disabled:opacity-50"
                  >
                    연결하고 알리기
                  </button>
                </form>
              )}
            </li>
          );
        })}
      </ul>
      {items.length >= PENDING_LIMIT && (
        <p className="mt-3 text-center text-xs text-text3">
          오래된 제보부터 {PENDING_LIMIT}건만 보여요. 처리하고 새로고침하면 다음 제보가 보여요.
        </p>
      )}
    </>
  );
}

function ClosedList({ items }: { items: Submission[] }) {
  if (items.length === 0) {
    return <p className="py-10 text-center text-sm text-text3">처리한 제보가 없어요</p>;
  }
  const fmt = new Intl.DateTimeFormat("ko-KR", {
    timeZone: "Asia/Seoul",
    month: "numeric",
    day: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
  return (
    <>
      <ul className="divide-y divide-line overflow-hidden rounded-xl bg-surface1">
        {items.map((s) => (
          <li key={s.id} className="flex flex-wrap items-center justify-between gap-2 p-3 text-sm">
            <div className="min-w-0">
              <p className="truncate font-semibold">{s.title}</p>
              <p className="mt-0.5 truncate text-[13px] text-text3">
                {s.eventId ? (
                  <Link href={`/events/edit?id=${encodeURIComponent(s.eventId)}`} className="underline">
                    연결된 행사
                  </Link>
                ) : (
                  s.url
                )}
                {s.notifiedAt && " · 알림 보냄"}
              </p>
            </div>
            <p className="shrink-0 text-[13px] text-text3">
              <span className={s.status === "registered" ? "font-semibold text-primary" : "text-text2"}>
                {SUBMISSION_STATUS_LABELS[s.status]}
              </span>
              {s.resolvedAt && ` · ${fmt.format(s.resolvedAt)}`}
            </p>
          </li>
        ))}
      </ul>
      <p className="mt-3 text-center text-xs text-text3">최근 {CLOSED_LIMIT}건까지 보여요</p>
    </>
  );
}

function Action({ children, onClick, disabled }: {
  children: ReactNode;
  onClick: () => void;
  disabled?: boolean;
}) {
  return (
    <button
      onClick={onClick}
      disabled={disabled}
      className="h-9 rounded-lg border border-line px-3 text-[13px] font-semibold text-text2 disabled:opacity-50"
    >
      {children}
    </button>
  );
}
