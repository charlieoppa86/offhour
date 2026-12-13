"use client";

import Link from "next/link";
import { useEffect, useMemo, useState, type ReactNode } from "react";
import {
  CHANNEL_LABELS,
  fetchNewCandidates,
  NEW_LIMIT,
  setCandidateStatus,
  setManyStatus,
  type Candidate,
  type Channel,
} from "@/lib/candidates";
import { REGIONS } from "@/lib/regions";

type Loaded = { kind: "loading" } | { kind: "error"; text: string } | { kind: "ready"; items: Candidate[] };

const PAGE = 100;
const EMPTY: Candidate[] = [];
const regionName = (code: string) => REGIONS.find((r) => r.code === code)?.name ?? code;

/**
 * ADM-03 팝업 후보. FN-02가 매주 월요일 네이버 블로그·뉴스에서 모은 제목·링크입니다.
 * 링크를 열어 실제 팝업이면 "행사로 등록"(공식 출처에서 기간·주소 확인), 아니면 "팝업 아님".
 */
export function CandidateList() {
  const [reload, setReload] = useState(0);
  const [result, setResult] = useState<{ key: number; list: Loaded } | null>(null);
  const list: Loaded = result?.key === reload ? result.list : { kind: "loading" };
  const [channel, setChannel] = useState<Channel>("naver_news");
  const [region, setRegion] = useState("");
  const [shown, setShown] = useState(PAGE);
  const [busy, setBusy] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    fetchNewCandidates()
      .then((items) => !cancelled && setResult({ key: reload, list: { kind: "ready", items } }))
      .catch((err: Error) => !cancelled && setResult({ key: reload, list: { kind: "error", text: err.message } }));
    return () => {
      cancelled = true;
    };
  }, [reload]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 4000);
    return () => clearTimeout(t);
  }, [toast]);

  const all = useMemo(
    () => (result?.key === reload && result.list.kind === "ready" ? result.list.items : EMPTY),
    [result, reload],
  );
  const counts = useMemo(() => {
    const c: Record<string, number> = {};
    for (const x of all) c[x.channel] = (c[x.channel] ?? 0) + 1;
    return c;
  }, [all]);
  const visible = useMemo(
    () =>
      all
        .filter((x) => x.channel === channel && (!region || x.region === region))
        .sort((a, b) => (b.postedAt ?? "").localeCompare(a.postedAt ?? "")),
    [all, channel, region],
  );

  const drop = (ids: string[]) =>
    setResult((r) =>
      r && r.list.kind === "ready"
        ? { ...r, list: { ...r.list, items: r.list.items.filter((x) => !ids.includes(x.id)) } }
        : r,
    );

  async function mark(c: Candidate, status: "rejected" | "duplicate") {
    setBusy(c.id);
    try {
      await setCandidateStatus(c.id, status);
      drop([c.id]);
    } catch (err) {
      setToast(`처리하지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusy(null);
    }
  }

  async function rejectAll() {
    const ids = visible.map((x) => x.id);
    if (!confirm(`지금 보이는 후보 ${ids.length}건을 모두 "팝업 아님"으로 처리할까요?`)) return;
    setBusy("all");
    try {
      await setManyStatus(ids, "rejected");
      drop(ids);
      setToast(`${ids.length}건을 팝업 아님으로 처리했어요`);
    } catch (err) {
      setToast(`처리하지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusy(null);
    }
  }

  return (
    <div>
      <div role="tablist" className="mb-4 flex gap-1 border-b border-line">
        {(["naver_news", "naver_blog"] as const).map((ch) => (
          <button
            key={ch}
            role="tab"
            aria-selected={ch === channel}
            onClick={() => {
              setChannel(ch);
              setShown(PAGE);
            }}
            className={`-mb-px border-b-2 px-4 py-2.5 text-sm font-semibold ${
              ch === channel ? "border-primary text-text1" : "border-transparent text-text3 hover:text-text2"
            }`}
          >
            {CHANNEL_LABELS[ch]} {counts[ch] ?? 0}
          </button>
        ))}
        <button onClick={() => setReload((n) => n + 1)} className="ml-auto px-3 text-sm text-text3 hover:text-text2">
          새로고침
        </button>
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
        <p className="text-sm text-text2">새 후보 {visible.length}건 (게시일 최신순)</p>
        {visible.length > 0 && (
          <button
            onClick={rejectAll}
            disabled={busy !== null}
            className="ml-auto h-9 rounded-lg border border-line px-3 text-[13px] font-semibold text-text2 disabled:opacity-50"
          >
            보이는 {visible.length}건 모두 팝업 아님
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
        <p className="py-10 text-center text-sm text-text3">새 후보가 없어요. 매주 월요일 아침에 새로 모여요.</p>
      )}

      {visible.length > 0 && (
        <ul className="divide-y divide-line overflow-hidden rounded-xl bg-surface1">
          {visible.slice(0, shown).map((c) => (
            <li key={c.id} className={`p-3 ${busy === c.id || busy === "all" ? "opacity-50" : ""}`}>
              <a
                href={c.url}
                target="_blank"
                rel="noopener noreferrer nofollow"
                className="font-semibold hover:text-primary hover:underline"
              >
                {c.title}
              </a>
              <p className="mt-0.5 text-[13px] text-text3">
                {regionName(c.region)} · {c.postedAt ?? "날짜 모름"} · 검색어 &quot;{c.keyword}&quot;
              </p>
              <div className="mt-2 flex flex-wrap gap-2">
                <Link
                  href={`/events/new?candidate=${encodeURIComponent(c.id)}`}
                  className="inline-flex h-8 items-center rounded-lg bg-primary px-3 text-[13px] font-semibold text-on-primary"
                >
                  행사로 등록
                </Link>
                <Action disabled={busy !== null} onClick={() => mark(c, "duplicate")}>
                  이미 있음
                </Action>
                <Action disabled={busy !== null} onClick={() => mark(c, "rejected")}>
                  팝업 아님
                </Action>
              </div>
            </li>
          ))}
        </ul>
      )}
      {visible.length > shown && (
        <button
          onClick={() => setShown((n) => n + PAGE)}
          className="mt-3 w-full rounded-lg border border-line py-2 text-sm text-text2"
        >
          {visible.length - shown}건 더 보기
        </button>
      )}
      {all.length >= NEW_LIMIT && (
        <p className="mt-3 text-center text-xs text-text3">
          최근 수집한 {NEW_LIMIT}건까지만 불러왔어요. 처리하고 새로고침하면 다음 후보가 보여요.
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

function Action({ children, onClick, disabled }: { children: ReactNode; onClick: () => void; disabled?: boolean }) {
  return (
    <button
      onClick={onClick}
      disabled={disabled}
      className="h-8 rounded-lg border border-line px-3 text-[13px] font-semibold text-text2 disabled:opacity-50"
    >
      {children}
    </button>
  );
}
