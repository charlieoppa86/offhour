"use client";

import Link from "next/link";
import { useEffect, useState, type ReactNode } from "react";
import { STATUS_LABELS } from "@/lib/events";
import {
  ageOf,
  CLOSED_LABELS,
  CLOSED_LIMIT,
  closeReports,
  fetchClosedReports,
  fetchOpenReports,
  fetchReportedEvents,
  groupByEvent,
  OPEN_LIMIT,
  PROMISE_HOURS,
  REASON_LABELS,
  type Report,
  type ReportedEvent,
  type ReportGroup,
} from "@/lib/reports";

type Tab = "open" | "closed";
type Loaded =
  | { kind: "error"; text: string }
  | { kind: "ready"; reports: Report[]; events: Map<string, ReportedEvent> };

async function load(tab: Tab): Promise<Loaded> {
  const reports = await (tab === "open" ? fetchOpenReports() : fetchClosedReports());
  const events = await fetchReportedEvents(reports.map((r) => r.eventId));
  return { kind: "ready", reports, events };
}

/** ADM-04 신고 처리. 같은 행사 신고는 한 묶음으로 보고 한 번에 처리합니다. */
export function ReportList() {
  const [tab, setTab] = useState<Tab>("open");
  const [reload, setReload] = useState(0);
  const key = `${tab}|${reload}`;
  // 결과를 요청 키와 함께 저장 → 키가 바뀌면 곧바로 "불러오는 중" (effect 안에서 setState 하지 않음)
  const [result, setResult] = useState<{ key: string; list: Loaded } | null>(null);
  const list = result?.key === key ? result.list : ({ kind: "loading" } as const);
  const [busy, setBusy] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    load(tab)
      .then((l) => !cancelled && setResult({ key, list: l }))
      .catch((err: Error) => !cancelled && setResult({ key, list: { kind: "error", text: err.message } }));
    return () => {
      cancelled = true;
    };
  }, [key, tab]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 3000);
    return () => clearTimeout(t);
  }, [toast]);

  async function close(group: ReportGroup, status: "resolved" | "rejected", title: string) {
    setBusy(group.eventId);
    try {
      await closeReports(
        group.reports.map((r) => r.id),
        status,
      );
      // 미처리 목록에서 빠집니다
      setResult((r) =>
        r && r.list.kind === "ready"
          ? { ...r, list: { ...r.list, reports: r.list.reports.filter((x) => x.eventId !== group.eventId) } }
          : r,
      );
      setToast(`"${title}" 신고 ${group.reports.length}건 → ${CLOSED_LABELS[status]}`);
    } catch (err) {
      setToast(`처리하지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusy(null);
    }
  }

  const now = new Date();

  return (
    <div>
      <div role="tablist" className="mb-4 flex gap-1 border-b border-line">
        {(
          [
            ["open", "미처리"],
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

      {list.kind === "ready" && tab === "open" && (
        <OpenGroups
          groups={groupByEvent(list.reports)}
          events={list.events}
          now={now}
          busy={busy}
          onClose={close}
          truncated={list.reports.length >= OPEN_LIMIT}
        />
      )}
      {list.kind === "ready" && tab === "closed" && <ClosedList reports={list.reports} events={list.events} />}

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

function eventTitle(event: ReportedEvent | undefined, eventId: string) {
  return event?.title ?? `없는 행사 (${eventId})`;
}

function OpenGroups({ groups, events, now, busy, onClose, truncated }: {
  groups: ReportGroup[];
  events: Map<string, ReportedEvent>;
  now: Date;
  busy: string | null;
  onClose: (g: ReportGroup, s: "resolved" | "rejected", title: string) => void;
  truncated: boolean;
}) {
  if (groups.length === 0) {
    return <p className="py-10 text-center text-sm text-text3">미처리 신고가 없어요</p>;
  }
  const overdue = groups.filter((g) => ageOf(g.oldest, now).overdue).length;
  return (
    <>
      <p className="mb-3 text-sm text-text2">
        행사 {groups.length}곳 · 신고 {groups.reduce((n, g) => n + g.reports.length, 0)}건
        {overdue > 0 && (
          <span className="ml-2 font-semibold text-error">
            {PROMISE_HOURS}시간 지남 {overdue}곳
          </span>
        )}
      </p>
      <ul className="space-y-3">
        {groups.map((g) => {
          const event = events.get(g.eventId);
          const title = eventTitle(event, g.eventId);
          const age = ageOf(g.oldest, now);
          const isBusy = busy === g.eventId;
          return (
            <li key={g.eventId} className={`rounded-xl bg-surface1 p-4 ${isBusy ? "opacity-50" : ""}`}>
              <div className="flex flex-wrap items-start justify-between gap-2">
                <div className="min-w-0">
                  <p className="font-semibold">
                    {title}
                    {event && event.status !== "published" && (
                      <span className="ml-2 rounded bg-surface3 px-1.5 py-0.5 text-xs text-text2">
                        {STATUS_LABELS[event.status]}
                      </span>
                    )}
                  </p>
                  {event && (
                    <p className="mt-0.5 text-[13px] tabular-nums text-text3">
                      {event.startDate} ~ {event.endDate}
                    </p>
                  )}
                </div>
                <p className={`shrink-0 text-[13px] ${age.overdue ? "font-semibold text-error" : "text-text3"}`}>
                  신고 {g.reports.length}건 · 첫 신고 {age.text}
                </p>
              </div>

              <div className="mt-3 flex flex-wrap gap-1.5">
                {g.reasons.map(([reason, n]) => (
                  <span key={reason} className="rounded-lg bg-surface2 px-2 py-1 text-[13px]">
                    {REASON_LABELS[reason]}
                    {n > 1 && <span className="ml-1 font-semibold text-primary">{n}</span>}
                  </span>
                ))}
              </div>
              {g.memos.length > 0 && (
                <ul className="mt-2 space-y-1 text-[13px] text-text2">
                  {g.memos.map((m, i) => (
                    <li key={i} className="border-l-2 border-line pl-2">
                      {m}
                    </li>
                  ))}
                </ul>
              )}

              <div className="mt-4 flex flex-wrap gap-2">
                {event && (
                  <Link
                    href={`/events/edit?id=${encodeURIComponent(g.eventId)}`}
                    className="inline-flex h-9 items-center rounded-lg border border-line px-3 text-[13px] font-semibold text-text2"
                  >
                    행사 수정
                  </Link>
                )}
                <Action primary disabled={isBusy} onClick={() => onClose(g, "resolved", title)}>
                  고쳤어요
                </Action>
                <Action disabled={isBusy} onClick={() => onClose(g, "rejected", title)}>
                  문제없음
                </Action>
              </div>
            </li>
          );
        })}
      </ul>
      {truncated && (
        <p className="mt-3 text-center text-xs text-text3">
          오래된 신고부터 {OPEN_LIMIT}건만 보여요. 처리하고 새로고침하면 다음 신고가 보여요.
        </p>
      )}
    </>
  );
}

function ClosedList({ reports, events }: { reports: Report[]; events: Map<string, ReportedEvent> }) {
  if (reports.length === 0) {
    return <p className="py-10 text-center text-sm text-text3">처리한 신고가 없어요</p>;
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
        {reports.map((r) => (
          <li key={r.id} className="flex flex-wrap items-center justify-between gap-2 p-3 text-sm">
            <div className="min-w-0">
              <p className="truncate font-semibold">{eventTitle(events.get(r.eventId), r.eventId)}</p>
              <p className="mt-0.5 text-[13px] text-text3">
                {REASON_LABELS[r.reason]}
                {r.memo && ` · ${r.memo}`}
              </p>
            </div>
            <p className="shrink-0 text-[13px] text-text3">
              <span className={r.status === "resolved" ? "font-semibold text-primary" : "text-text2"}>
                {r.status === "open" ? "미처리" : CLOSED_LABELS[r.status]}
              </span>
              {r.resolvedAt && ` · ${fmt.format(r.resolvedAt)}`}
            </p>
          </li>
        ))}
      </ul>
      <p className="mt-3 text-center text-xs text-text3">최근 {CLOSED_LIMIT}건까지 보여요</p>
    </>
  );
}

function Action({ children, onClick, disabled, primary }: {
  children: ReactNode;
  onClick: () => void;
  disabled?: boolean;
  primary?: boolean;
}) {
  return (
    <button
      onClick={onClick}
      disabled={disabled}
      className={`h-9 rounded-lg px-3 text-[13px] font-semibold disabled:opacity-50 ${
        primary ? "bg-primary text-on-primary" : "border border-line text-text2"
      }`}
    >
      {children}
    </button>
  );
}
