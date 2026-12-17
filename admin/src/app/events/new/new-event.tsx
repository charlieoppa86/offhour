"use client";

import { useRouter, useSearchParams } from "next/navigation";
import { useEffect, useState } from "react";
import { EventForm } from "@/components/event-form";
import { emptyEventForm, type EventFormValues } from "@shared/event-schema";
import { popupDraft } from "@shared/popup-draft";
import { REGION_CODES } from "@/lib/regions";
import { Facts } from "@/app/candidates/candidate-list";
import { CHANNEL_LABELS, decideGroups, fetchGroup, fetchGroupPosts, type GroupPost, type PopupGroup } from "@/lib/candidates";
import { fetchSubmission, PUSH_LABELS, resolveSubmission, type Submission } from "@/lib/submissions";
import { announceRegistered, type CandidateList } from "@/lib/registered-channel";
import { canRegister, decideFairs, fairDraft, fairPeriod, fetchFair, venueName, type FairCandidate } from "@/lib/fair-candidates";

type LoadState =
  | { kind: "loading" }
  | { kind: "error"; text: string }
  | { kind: "ready"; submission: Submission };

/**
 * 제보로 시작하면: 행사명·공식 링크·지역을 채우고, 저장하면 제보를 "등록됨"으로 처리해 제보자에게 알립니다.
 * 팝업 후보 묶음(ADM-03)으로 시작하면: 글에서 찾은 정보로 폼을 미리 채우고(행사명·브랜드 초안, 기간·주소·운영 시간,
 * 대표 이미지 자동 찾기), 저장하면 묶음과 그 안의 글을 "등록함"으로 바꿉니다. 미리 채운 값은 운영자가 확인·수정합니다.
 * 박람회 후보(ADM-11)로 시작하면: 전시장 공식 일정 값으로 채우고(종류 박람회, 전시장 지역·주소, 포스터 복사),
 * 저장하면 후보를 "등록함"으로 바꿉니다.
 */
export function NewEvent() {
  const params = useSearchParams();
  const groupId = params.get("group");
  if (groupId) return <FromGroup id={groupId} />;
  const fairId = params.get("fair");
  if (fairId) return <FromFair id={fairId} />;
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

/** 후보로 등록을 마치면 후보 목록으로 돌아감 (목록을 새로 읽어 방금 등록한 후보는 빠짐, 안내는 ?registered=) */
const backToList = (path: CandidateList, title: string) => `${path}?registered=${encodeURIComponent(title)}`;

/**
 * 등록을 마친 뒤: 목록 탭에 알리고(다시 읽기 + 안내), 새 탭으로 열린 등록 화면이면 닫음.
 * 닫을 수 없는 탭(주소로 직접 연 경우 등)은 지금처럼 목록으로 돌아감
 */
function finishRegistration(router: ReturnType<typeof useRouter>, list: CandidateList, title: string) {
  announceRegistered(list, title);
  window.close();
  setTimeout(() => router.replace(backToList(list, title)), 300);
}

function FromGroup({ id }: { id: string }) {
  const router = useRouter();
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
  // 글에서 찾은 정보로 미리 채운 초안 (2026-12-14 결정: 운영자가 확인·수정). 가장 많은 글이 말한 값을 씁니다.
  const draft = popupDraft(g);
  const { start, end, address, hours } = g.facts;
  const initial: EventFormValues = {
    ...emptyEventForm,
    title: draft.title,
    brand: draft.brand,
    category: "popup",
    region: REGION_CODES.includes(g.region) ? g.region : "",
    startDate: start?.value ?? "",
    endDate: end?.value ?? "",
    address: address?.value ?? "",
    openingHours: hours?.value ?? "",
    sourceName: g.newsCount > 0 ? "언론 보도" : "",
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
          아래 칸은 글 제목·요약에서 찾은 정보로 <b className="text-text2">미리 채운 초안</b>이에요. 행사명·기간·주소·운영 시간이 맞는지
          공식 인스타그램·홈페이지에서 확인해 고쳐 주세요. 대표 이미지는 로고 검색이나 관련 기사 이미지로 자동으로 넣어 두니, 더 나은
          이미지가 있으면 파일을 올리거나 주소로 바꿔 주세요. 저장하면 이 묶음의 글 {g.count}개가 모두 &quot;등록함&quot;으로 바뀌어요.
        </p>
      </div>
      <EventForm
        initial={initial}
        autoImageGroupId={g.id}
        onSaved={async (eventId) => {
          await decideGroups([g.id], "registered", eventId);
          finishRegistration(router, "/candidates", g.title);
          return "팝업 후보를 등록함으로 바꿨어요. 이 탭을 닫고 목록으로 돌아가요";
        }}
      />
    </>
  );
}

type FairLoad = { kind: "loading" } | { kind: "error"; text: string } | { kind: "ready"; fair: FairCandidate };

function FromFair({ id }: { id: string }) {
  const router = useRouter();
  const [load, setLoad] = useState<FairLoad>({ kind: "loading" });

  useEffect(() => {
    fetchFair(id)
      .then((c) => {
        if (!c) return setLoad({ kind: "error", text: "박람회 후보를 찾지 못했어요" });
        if (c.status !== "new") return setLoad({ kind: "error", text: "이미 처리된 박람회 후보예요" });
        if (!canRegister(c)) return setLoad({ kind: "error", text: `${venueName(c.venue)}는 앱 지역 목록에 없어 아직 등록할 수 없어요` });
        setLoad({ kind: "ready", fair: c });
      })
      .catch((err: Error) => setLoad({ kind: "error", text: err.message }));
  }, [id]);

  if (load.kind === "loading") return <p className="text-sm text-text3">박람회 후보 불러오는 중…</p>;
  if (load.kind === "error") return <p className="text-sm text-error">{load.text}</p>;

  const c = load.fair;
  const { fee, homepage } = c.detail;
  return (
    <>
      <div className="mb-6 max-w-2xl rounded-xl bg-surface1 p-4 text-sm">
        <p className="font-semibold">박람회 후보로 등록하는 중</p>
        <p className="mt-1 text-text2">
          {c.title} · {venueName(c.venue)} {c.hall} · {fairPeriod(c)}
        </p>
        {fee && <p className="mt-1 text-[13px] text-text2">입장료: {fee}</p>}
        <p className="mt-1 flex gap-3 text-[13px]">
          <a href={c.url} target="_blank" rel="noopener noreferrer nofollow" className="text-primary underline">
            전시장 페이지
          </a>
          {homepage && (
            <a href={homepage} target="_blank" rel="noopener noreferrer nofollow" className="text-primary underline">
              행사 홈페이지
            </a>
          )}
        </p>
        <p className="mt-2 text-text3">
          아래 칸은 {venueName(c.venue)} 공식 일정에서 가져온 <b className="text-text2">초안</b>이에요. 소비자용 박람회가 맞는지, 기간·관람
          시간이 맞는지 행사 홈페이지에서 한 번 더 확인해 주세요. 행사명은 앱에 맞게 짧게 다듬어도 돼요. 대표 이미지는 전시장 포스터를
          복사해 넣어요. 저장하면 이 후보가 &quot;등록함&quot;으로 바뀌어요.
        </p>
      </div>
      <EventForm
        initial={fairDraft(c)}
        autoImageUrl={c.imageUrl}
        onSaved={async (eventId) => {
          await decideFairs([c.id], "registered", eventId);
          finishRegistration(router, "/fair-candidates", c.title);
          return "박람회 후보를 등록함으로 바꿨어요. 이 탭을 닫고 목록으로 돌아가요";
        }}
      />
    </>
  );
}
