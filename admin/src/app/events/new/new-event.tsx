"use client";

import { useSearchParams } from "next/navigation";
import { useEffect, useState } from "react";
import { EventForm } from "@/components/event-form";
import { emptyEventForm, type EventFormValues } from "@shared/event-schema";
import { REGION_CODES } from "@/lib/regions";
import { Facts } from "@/app/candidates/candidate-list";
import { CHANNEL_LABELS, decideGroups, fetchGroup, fetchGroupPosts, type GroupPost, type PopupGroup } from "@/lib/candidates";
import { fetchSubmission, PUSH_LABELS, resolveSubmission, type Submission } from "@/lib/submissions";

type LoadState =
  | { kind: "loading" }
  | { kind: "error"; text: string }
  | { kind: "ready"; submission: Submission };

/**
 * 제보로 시작하면: 행사명·공식 링크·지역을 채우고, 저장하면 제보를 "등록됨"으로 처리해 제보자에게 알립니다.
 * 팝업 후보 묶음(ADM-03)으로 시작하면: 지역·종류(팝업)만 채우고, 저장하면 묶음과 그 안의 글을 "등록함"으로 바꿉니다.
 */
export function NewEvent() {
  const params = useSearchParams();
  const groupId = params.get("group");
  if (groupId) return <FromGroup id={groupId} />;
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

type GroupLoad =
  | { kind: "loading" }
  | { kind: "error"; text: string }
  | { kind: "ready"; group: PopupGroup; posts: GroupPost[] };

function FromGroup({ id }: { id: string }) {
  const [load, setLoad] = useState<GroupLoad>({ kind: "loading" });

  useEffect(() => {
    Promise.all([fetchGroup(id), fetchGroupPosts(id)])
      .then(([g, posts]) => {
        if (!g) return setLoad({ kind: "error", text: "팝업 후보를 찾지 못했어요" });
        if (g.status !== "new") return setLoad({ kind: "error", text: "이미 처리된 팝업 후보예요" });
        setLoad({ kind: "ready", group: g, posts });
      })
      .catch((err: Error) => setLoad({ kind: "error", text: err.message }));
  }, [id]);

  if (load.kind === "loading") return <p className="text-sm text-text3">팝업 후보 불러오는 중…</p>;
  if (load.kind === "error") return <p className="text-sm text-error">{load.text}</p>;

  const { group: g, posts } = load;
  // 글에서 찾은 정보는 칸에 채우지 않고 단서로만 보여 줍니다. 행사명·기간·주소는 운영자가 공식 출처에서 확인해 씁니다.
  const initial: EventFormValues = {
    ...emptyEventForm,
    category: "popup",
    region: REGION_CODES.includes(g.region) ? g.region : "",
  };
  return (
    <>
      <div className="mb-6 max-w-2xl rounded-xl bg-surface1 p-4 text-sm">
        <p className="font-semibold">팝업 후보로 등록하는 중</p>
        <p className="mt-1 text-text2">{g.title}</p>
        <Facts group={g} />
        <ul className="mt-2 max-h-48 space-y-1 overflow-y-auto">
          {posts.map((p) => (
            <li key={p.id} className="truncate text-[13px]">
              <span className="text-text3">{CHANNEL_LABELS[p.channel]} · </span>
              <a href={p.url} target="_blank" rel="noopener noreferrer nofollow" className="text-primary underline">
                {p.title}
              </a>
            </li>
          ))}
        </ul>
        <p className="mt-2 text-text3">
          블로그·기사 내용은 옮기지 말고, 브랜드 공식 인스타그램·홈페이지에서 팝업명·기간·주소·운영 시간·이미지를 확인해 입력해 주세요.
          저장하면 이 묶음의 글 {g.count}개가 모두 &quot;등록함&quot;으로 바뀌고, 다음 주에 같은 팝업 글이 모여도 다시 보이지 않아요.
        </p>
      </div>
      <EventForm
        initial={initial}
        onSaved={async (eventId) => {
          await decideGroups([g.id], "registered", eventId);
          return "팝업 후보를 등록함으로 바꿨어요";
        }}
      />
    </>
  );
}
