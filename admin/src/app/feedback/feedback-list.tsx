"use client";

import { useEffect, useState } from "react";
import { ageOf } from "@/lib/reports";
import { FEEDBACK_LIMIT, fetchFeedback, setFeedbackRead, type Feedback } from "@/lib/feedback";

type Tab = "unread" | "all";
type Loaded = { kind: "error"; text: string } | { kind: "ready"; items: Feedback[] };

const fullTime = (d?: Date) =>
  d?.toLocaleString("ko-KR", { timeZone: "Asia/Seoul", dateStyle: "medium", timeStyle: "short" }) ?? "방금";

/** ADM-06 피드백 목록. 안 읽음 / 전체 탭, 최신순. */
export function FeedbackList() {
  const [tab, setTab] = useState<Tab>("unread");
  const [reload, setReload] = useState(0);
  // 결과를 요청 키와 함께 저장 → 새로고침하면 곧바로 "불러오는 중" (effect 안에서 setState 하지 않음)
  const [result, setResult] = useState<{ key: number; list: Loaded } | null>(null);
  const list = result?.key === reload ? result.list : ({ kind: "loading" } as const);
  const [busy, setBusy] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    fetchFeedback()
      .then((items) => !cancelled && setResult({ key: reload, list: { kind: "ready", items } }))
      .catch((err: Error) => !cancelled && setResult({ key: reload, list: { kind: "error", text: err.message } }));
    return () => {
      cancelled = true;
    };
  }, [reload]);

  async function toggleRead(f: Feedback) {
    setBusy(f.id);
    setError(null);
    try {
      await setFeedbackRead(f.id, !f.readAt);
      // 안 읽음 탭에서는 읽음 처리한 글이 바로 빠집니다
      setResult((r) =>
        r && r.list.kind === "ready"
          ? {
              ...r,
              list: {
                ...r.list,
                items: r.list.items.map((x) => (x.id === f.id ? { ...x, readAt: f.readAt ? undefined : new Date() } : x)),
              },
            }
          : r,
      );
    } catch (err) {
      setError(`처리하지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusy(null);
    }
  }

  const all = list.kind === "ready" ? list.items : [];
  const unread = all.filter((f) => !f.readAt);
  const shown = tab === "unread" ? unread : all;
  const now = new Date();

  return (
    <div>
      <div role="tablist" className="mb-4 flex gap-1 border-b border-line">
        {(
          [
            ["unread", `안 읽음 ${list.kind === "ready" ? unread.length : ""}`],
            ["all", `전체 ${list.kind === "ready" ? all.length : ""}`],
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
            {label.trim()}
          </button>
        ))}
        <button onClick={() => setReload((n) => n + 1)} className="ml-auto px-3 text-sm text-text3 hover:text-text2">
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
      {error && <p className="mb-3 text-sm text-error">{error}</p>}

      {list.kind === "ready" && shown.length === 0 && (
        <p className="py-10 text-center text-sm text-text3">
          {tab === "unread" ? "안 읽은 피드백이 없어요" : "아직 받은 피드백이 없어요"}
        </p>
      )}
      {list.kind === "ready" && shown.length > 0 && (
        <>
          <p className="mb-3 text-sm text-text2">
            최신순{all.length >= FEEDBACK_LIMIT ? ` · 최근 ${FEEDBACK_LIMIT}건만 보여요` : ""}
          </p>
          <ul className="space-y-3">
            {shown.map((f) => (
              <li
                key={f.id}
                className={`rounded-xl bg-surface1 p-4 ${busy === f.id ? "opacity-50" : ""} ${f.readAt ? "opacity-70" : ""}`}
              >
                <div className="flex flex-wrap items-center justify-between gap-2 text-[13px] text-text3">
                  <span title={fullTime(f.createdAt)}>
                    {!f.readAt && <span className="mr-2 inline-block h-2 w-2 rounded-full bg-primary align-middle" />}
                    {ageOf(f.createdAt, now).text} · {fullTime(f.createdAt)}
                  </span>
                  <span>
                    {f.platform || "?"} · v{f.appVersion ?? "?"}
                  </span>
                </div>
                <p className="mt-2 whitespace-pre-wrap break-words">{f.text}</p>
                <div className="mt-3 flex flex-wrap items-center justify-between gap-2">
                  <span className="truncate font-mono text-[12px] text-text3" title="보낸 사용자 (익명 UID)">
                    {f.uid}
                  </span>
                  <button
                    disabled={busy === f.id}
                    onClick={() => toggleRead(f)}
                    className="inline-flex h-9 items-center rounded-lg border border-line px-3 text-[13px] font-semibold text-text2 hover:bg-surface2 disabled:opacity-50"
                  >
                    {f.readAt ? "안 읽음으로" : "읽음"}
                  </button>
                </div>
              </li>
            ))}
          </ul>
        </>
      )}
    </div>
  );
}
