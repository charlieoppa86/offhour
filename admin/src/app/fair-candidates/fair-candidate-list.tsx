"use client";

import Link from "next/link";
import { CategorySelect } from "@/components/category-select";
import { useRouter, useSearchParams } from "next/navigation";
import { onRegistered } from "@/lib/registered-channel";
import { useEffect, useMemo, useState, type ReactNode } from "react";
import { FAIR_VENUE_CODES, type FairVenue } from "@shared/fair-venues";
import { FAIR_AUDIENCE_LABELS, FAIR_AUDIENCES, type FairAudience } from "@shared/candidate-categories";
import {
  canRegister,
  decideFairs,
  fairPeriod,
  fetchNewFairs,
  setFairAudience,
  sortFairs,
  venueName,
  type FairCandidate,
  type FairDecision,
} from "@/lib/fair-candidates";

type Loaded = { kind: "loading" } | { kind: "error"; text: string } | { kind: "ready"; items: FairCandidate[] };

const EMPTY: FairCandidate[] = [];

/**
 * ADM-11 박람회 후보 목록. 분류 탭(전체 / B2C / B2B / 세미나·학회 / 교육 / 취·창업 / 기타)과 전시장으로 거르고,
 * 후보마다 "등록"(등록 화면 초안) / "이미 있음" / "박람회 아님" / "삭제"로 처리합니다.
 * 분류는 제목 단어로 매긴 첫 판단이라 후보마다 고칠 수 있습니다.
 */
export function FairCandidateList() {
  const [reload, setReload] = useState(0);
  const [result, setResult] = useState<{ key: number; list: Loaded } | null>(null);
  const list: Loaded = result?.key === reload ? result.list : { kind: "loading" };
  const [audience, setAudience] = useState<FairAudience | "">("b2c"); // "" = 전체
  const [venue, setVenue] = useState<FairVenue | "">("");
  const [busy, setBusy] = useState<string | null>(null);
  const router = useRouter();
  const registered = useSearchParams().get("registered");
  const [toast, setToast] = useState<string | null>(() => (registered ? `"${registered}" 등록했어요` : null));

  // 등록을 마치고 돌아온 안내는 한 번만: 주소에서 ?registered= 를 지움 (새로고침해도 다시 안 뜸)
  useEffect(() => {
    if (registered) router.replace("/fair-candidates");
  }, [registered, router]);

  useEffect(() => {
    let cancelled = false;
    fetchNewFairs()
      .then((items) => !cancelled && setResult({ key: reload, list: { kind: "ready", items: sortFairs(items) } }))
      .catch((err: Error) => !cancelled && setResult({ key: reload, list: { kind: "error", text: err.message } }));
    return () => {
      cancelled = true;
    };
  }, [reload]);

  // 새 탭에서 등록을 마치면 이 목록을 다시 읽고 안내 (lib/registered-channel.ts)
  useEffect(
    () =>
      onRegistered("/fair-candidates", (title) => {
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

  const all = useMemo(
    () => (result?.key === reload && result.list.kind === "ready" ? result.list.items : EMPTY),
    [result, reload],
  );
  const inVenue = useMemo(() => all.filter((c) => !venue || c.venue === venue), [all, venue]);
  const visible = useMemo(() => inVenue.filter((c) => !audience || c.audience === audience), [inVenue, audience]);
  const counts = useMemo(
    () => Object.fromEntries(FAIR_AUDIENCES.map((a) => [a, inVenue.filter((c) => c.audience === a).length])),
    [inVenue],
  );

  async function changeAudience(id: string, next: FairAudience) {
    setBusy(id);
    try {
      await setFairAudience(id, next);
      setResult((r) =>
        r && r.list.kind === "ready"
          ? { ...r, list: { ...r.list, items: r.list.items.map((x) => (x.id === id ? { ...x, audience: next, hints: [] } : x)) } }
          : r,
      );
      setToast(`분류를 ${FAIR_AUDIENCE_LABELS[next]}(으)로 바꿨어요`);
    } catch (err) {
      setToast(`분류를 바꾸지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusy(null);
    }
  }

  async function decide(ids: string[], status: Exclude<FairDecision, "registered">, busyKey: string) {
    setBusy(busyKey);
    try {
      await decideFairs(ids, status);
      setResult((r) =>
        r && r.list.kind === "ready"
          ? { ...r, list: { ...r.list, items: r.list.items.filter((x) => !ids.includes(x.id)) } }
          : r,
      );
      if (ids.length > 1) setToast(`후보 ${ids.length}개를 박람회 아님으로 처리했어요`);
      else if (status === "deleted") setToast("목록에서 삭제했어요");
    } catch (err) {
      setToast(`처리하지 못했어요: ${(err as Error).message}`);
    } finally {
      setBusy(null);
    }
  }

  function rejectAll() {
    if (!confirm(`지금 보이는 후보 ${visible.length}개를 모두 "박람회 아님"으로 처리할까요?`)) return;
    return decide(
      visible.map((c) => c.id),
      "rejected",
      "all",
    );
  }

  return (
    <div>
      <div className="mb-3 flex flex-wrap gap-1" role="tablist" aria-label="분류">
        <button
          role="tab"
          aria-selected={audience === ""}
          onClick={() => setAudience("")}
          className={`h-9 rounded-lg px-3 text-[13px] font-semibold ${
            audience === "" ? "bg-primary text-on-primary" : "border border-line text-text2"
          }`}
        >
          전체 {inVenue.length}
        </button>
        {FAIR_AUDIENCES.map((a) => (
          <button
            key={a}
            role="tab"
            aria-selected={audience === a}
            onClick={() => setAudience(a)}
            className={`h-9 rounded-lg px-3 text-[13px] font-semibold ${
              audience === a ? "bg-primary text-on-primary" : "border border-line text-text2"
            }`}
          >
            {FAIR_AUDIENCE_LABELS[a]} {counts[a] ?? 0}
          </button>
        ))}
      </div>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <select
          value={venue}
          onChange={(e) => setVenue(e.target.value as FairVenue | "")}
          className="h-9 rounded-lg border border-line bg-surface2 px-2 text-[13px]"
          aria-label="전시장"
        >
          <option value="">전체 전시장</option>
          {FAIR_VENUE_CODES.map((v) => (
            <option key={v} value={v}>
              {venueName(v)}
            </option>
          ))}
        </select>
        <p className="text-sm text-text2">박람회 {visible.length}개 · 빨리 시작하는 순 · 끝난 행사는 빼고 보여 줘요</p>
        <button onClick={() => setReload((n) => n + 1)} className="px-2 text-sm text-text3 hover:text-text2">
          새로고침
        </button>
        {/* 전체·B2C 탭에서는 소비자 박람회가 섞여 있어 한꺼번에 처리하지 않음 */}
        {audience !== "" && audience !== "b2c" && visible.length > 0 && (
          <button
            onClick={rejectAll}
            disabled={busy !== null}
            className="ml-auto h-9 rounded-lg border border-line px-3 text-[13px] font-semibold text-text2 disabled:opacity-50"
          >
            보이는 {visible.length}개 모두 박람회 아님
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
        <p className="py-10 text-center text-sm text-text3">처리할 후보가 없어요. 매주 월·목요일 아침에 새로 모여요.</p>
      )}

      {visible.length > 0 && (
        <ul className="divide-y divide-line overflow-hidden rounded-xl bg-surface1">
          {visible.map((c) => (
            <FairItem
              key={c.id}
              fair={c}
              dimmed={busy === c.id || busy === "all"}
              disabled={busy !== null}
              onAudience={(next) => changeAudience(c.id, next)}
              onDecide={(status) => {
                if (status === "deleted" && !confirm(`"${c.title}"을(를) 목록에서 삭제할까요?`)) return;
                return decide([c.id], status, c.id);
              }}
            />
          ))}
        </ul>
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

function FairItem({
  fair: c,
  dimmed,
  disabled,
  onAudience,
  onDecide,
}: {
  fair: FairCandidate;
  dimmed: boolean;
  disabled: boolean;
  onAudience: (audience: FairAudience) => void;
  onDecide: (status: "rejected" | "duplicate" | "deleted") => void;
}) {
  const { hours, fee, organizer, homepage } = c.detail;
  const meta = [venueName(c.venue), c.hall, fairPeriod(c), c.kind].filter(Boolean).join(" · ");
  const facts = [hours && `관람 ${hours}`, fee && `입장료 ${fee}`, organizer && `주최 ${organizer}`].filter(Boolean);
  return (
    <li className={`flex gap-3 p-3 ${dimmed ? "opacity-50" : ""}`}>
      <div className="aspect-[4/5] w-14 shrink-0 overflow-hidden rounded-lg bg-surface2">
        {c.imageUrl && (
          // 정적 내보내기라 next/image 최적화를 쓰지 않습니다. 전시장 포스터를 그대로 보여 줌 (관리자만 봄)
          // eslint-disable-next-line @next/next/no-img-element
          <img src={c.imageUrl} alt="" referrerPolicy="no-referrer" className="h-full w-full object-cover" />
        )}
      </div>
      <div className="min-w-0 flex-1">
        <div className="flex items-start gap-2">
          <p className="flex-1 font-semibold">{c.title}</p>
          <CategorySelect
            value={c.audience}
            options={FAIR_AUDIENCES}
            labels={FAIR_AUDIENCE_LABELS}
            disabled={disabled}
            onChange={onAudience}
          />
        </div>
        <p className="mt-0.5 text-[13px] text-text3">{meta}</p>
        {facts.length > 0 && <p className="mt-1 text-[13px] text-text2">{facts.join(" · ")}</p>}
        {c.hints.length > 0 && <p className="mt-1 text-[12px] text-text3">분류 단서: {c.hints.join(" ")}</p>}
        <div className="mt-2 flex flex-wrap items-center gap-2">
          {canRegister(c) ? (
            <Link
              href={`/events/new?fair=${encodeURIComponent(c.id)}`}
              target="_blank"
              rel="noopener"
              className="inline-flex h-8 items-center rounded-lg bg-primary px-3 text-[13px] font-semibold text-on-primary"
            >
              등록
            </Link>
          ) : (
            <span className="text-[12px] text-text3">{venueName(c.venue)}는 앱 지역 목록에 없어 지역을 추가해야 등록할 수 있어요</span>
          )}
          <Action disabled={disabled} onClick={() => onDecide("duplicate")}>
            이미 있음
          </Action>
          <Action disabled={disabled} onClick={() => onDecide("rejected")}>
            박람회 아님
          </Action>
          <Action disabled={disabled} danger onClick={() => onDecide("deleted")}>
            삭제
          </Action>
          <span className="ml-auto flex gap-3 text-[13px]">
            <a href={c.url} target="_blank" rel="noopener noreferrer nofollow" className="text-text2 hover:underline">
              전시장 페이지
            </a>
            {homepage && (
              <a href={homepage} target="_blank" rel="noopener noreferrer nofollow" className="text-text2 hover:underline">
                홈페이지
              </a>
            )}
          </span>
        </div>
      </div>
    </li>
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
