"use client";

import { useSearchParams } from "next/navigation";
import { useEffect, useState } from "react";
import { EventForm } from "@/components/event-form";
import { emptyEventForm, type EventFormValues } from "@shared/event-schema";
import { REGION_CODES } from "@/lib/regions";
import { fetchCandidate, setCandidateStatus, type Candidate } from "@/lib/candidates";
import { fetchSubmission, PUSH_LABELS, resolveSubmission, type Submission } from "@/lib/submissions";

type LoadState =
  | { kind: "loading" }
  | { kind: "error"; text: string }
  | { kind: "ready"; submission: Submission };

/**
 * 제보로 시작하면: 행사명·공식 링크·지역을 채우고, 저장하면 제보를 "등록됨"으로 처리해 제보자에게 알립니다.
 * 팝업 후보(ADM-03)로 시작하면: 행사명·지역·종류(팝업)를 채우고, 저장하면 후보를 "등록함"으로 바꿉니다.
 */
export function NewEvent() {
  const params = useSearchParams();
  const candidateId = params.get("candidate");
  if (candidateId) return <FromCandidate id={candidateId} />;
  return <FromSubmission submissionId={params.get("submission")} />;
}

function FromSubmission({ submissionId }: { submissionId: string | null }) {
  const [load, setLoad] = useState<LoadState>({ kind: "loading" });

  useEffect(() => {
    if (!submissionId) return;
    fetchSubmission(submissionId)
      .then((s) => {
        if (!s) return setLoad({ kind: "error", text: "제보를 찾지 못했어요" });
        if (s.status !== "pending") return setLoad({ kind: "error", text: "이미 처리된 제보예요" });
        setLoad({ kind: "ready", submission: s });
      })
      .catch((err: Error) => setLoad({ kind: "error", text: err.message }));
  }, [submissionId]);

  if (!submissionId) return <EventForm />;
  if (load.kind === "loading") return <p className="text-sm text-text3">제보 불러오는 중…</p>;
  if (load.kind === "error") return <p className="text-sm text-error">{load.text}</p>;

  const s = load.submission;
  const initial: EventFormValues = {
    ...emptyEventForm,
    title: s.title,
    officialUrl: s.url,
    region: REGION_CODES.includes(s.region) ? s.region : "",
  };
  return (
    <>
      <div className="mb-6 max-w-2xl rounded-xl bg-surface1 p-4 text-sm">
        <p className="font-semibold">제보로 등록하는 중</p>
        <p className="mt-1 text-text2">
          링크에서 기간·주소를 확인해 채워 주세요. 저장하면 제보가 &quot;등록됨&quot;으로 바뀌고 제보자에게 알림이 가요.
        </p>
        <a
          href={s.url}
          target="_blank"
          rel="noopener noreferrer nofollow"
          className="mt-2 block truncate text-primary underline"
        >
          {s.url}
        </a>
      </div>
      <EventForm
        initial={initial}
        onSaved={async (eventId) => {
          const res = await resolveSubmission({ submissionId: s.id, status: "registered", eventId });
          return PUSH_LABELS[res.push ?? "no-device"];
        }}
      />
    </>
  );
}

type CandidateLoad = { kind: "loading" } | { kind: "error"; text: string } | { kind: "ready"; candidate: Candidate };

function FromCandidate({ id }: { id: string }) {
  const [load, setLoad] = useState<CandidateLoad>({ kind: "loading" });

  useEffect(() => {
    fetchCandidate(id)
      .then((c) => {
        if (!c) return setLoad({ kind: "error", text: "후보를 찾지 못했어요" });
        if (c.status !== "new") return setLoad({ kind: "error", text: "이미 처리된 후보예요" });
        setLoad({ kind: "ready", candidate: c });
      })
      .catch((err: Error) => setLoad({ kind: "error", text: err.message }));
  }, [id]);

  if (load.kind === "loading") return <p className="text-sm text-text3">후보 불러오는 중…</p>;
  if (load.kind === "error") return <p className="text-sm text-error">{load.text}</p>;

  const c = load.candidate;
  // 블로그·기사 제목은 행사명이 아니라서 참고로만 보여 주고, 행사명·공식 링크는 운영자가 공식 출처에서 확인해 씁니다.
  const initial: EventFormValues = {
    ...emptyEventForm,
    category: "popup",
    region: REGION_CODES.includes(c.region) ? c.region : "",
  };
  return (
    <>
      <div className="mb-6 max-w-2xl rounded-xl bg-surface1 p-4 text-sm">
        <p className="font-semibold">팝업 후보로 등록하는 중</p>
        <p className="mt-1 text-text2">
          {c.title}
        </p>
        <a
          href={c.url}
          target="_blank"
          rel="noopener noreferrer nofollow"
          className="mt-2 block truncate text-primary underline"
        >
          {c.url}
        </a>
        <p className="mt-2 text-text3">
          블로그·기사 내용은 옮기지 말고, 브랜드 공식 인스타그램·홈페이지에서 팝업명·기간·주소·운영 시간·이미지를 확인해 입력해 주세요.
          저장하면 이 후보가 &quot;등록함&quot;으로 바뀌어요.
        </p>
      </div>
      <EventForm
        initial={initial}
        onSaved={async (eventId) => {
          await setCandidateStatus(c.id, "registered", eventId);
          return "팝업 후보를 등록함으로 바꿨어요";
        }}
      />
    </>
  );
}
