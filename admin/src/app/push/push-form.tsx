"use client";

import { useState, type FormEvent, type ReactNode } from "react";
import {
  isAdQuietHour,
  PUSH_BODY_MAX,
  PUSH_TITLE_MAX,
  pushText,
  regionTopic,
  sendPushSchema,
  TOPIC_ALL,
  type SendPushInput,
} from "@shared/push-schema";
import { RESULT_LABELS, sendPush } from "@/lib/push";
import { REGIONS } from "@/lib/regions";
import { eventIdFrom } from "@/lib/submissions";

type TargetKind = "all" | "region" | "user";
type LinkKind = "none" | "event" | "my" | "inbox";

const inputClass =
  "h-11 w-full rounded-xl border border-line bg-surface2 px-3 text-[15px] text-text1 outline-none focus:border-primary";

function Field({ label, hint, children }: { label: string; hint?: string; children: ReactNode }) {
  return (
    <label className="block">
      <span className="mb-1.5 block text-sm font-semibold text-text2">{label}</span>
      {children}
      {hint && <span className="mt-1 block text-[13px] text-text3">{hint}</span>}
    </label>
  );
}

function Choice<T extends string>({ value, options, onChange }: {
  value: T;
  options: readonly (readonly [T, string])[];
  onChange: (v: T) => void;
}) {
  return (
    <div className="flex flex-wrap gap-2">
      {options.map(([v, label]) => (
        <button
          key={v}
          type="button"
          onClick={() => onChange(v)}
          className={`h-10 rounded-full border px-4 text-sm ${
            value === v ? "border-primary bg-primary/15 font-semibold text-primary" : "border-line text-text2"
          }`}
        >
          {label}
        </button>
      ))}
    </div>
  );
}

/** ADM-10 푸시 보내기 폼. 검사는 함수와 같은 규칙(shared/push-schema.ts)으로 먼저 합니다. */
export function PushForm() {
  const [target, setTarget] = useState<TargetKind>("all");
  const [region, setRegion] = useState(REGIONS[0].code);
  const [uid, setUid] = useState("");
  const [title, setTitle] = useState("");
  const [body, setBody] = useState("");
  const [linkKind, setLinkKind] = useState<LinkKind>("none");
  const [eventId, setEventId] = useState("");
  const [ad, setAd] = useState(false);
  // 외국어 사용자(영어·일본어·중국어)에게도 자동 번역해서 보냄 (다국어 3단계)
  const [translate, setTranslate] = useState(true);
  const [sending, setSending] = useState(false);
  const [message, setMessage] = useState<{ kind: "ok" | "error"; text: string } | null>(null);

  const link =
    linkKind === "event" ? `/event/${eventIdFrom(eventId)}` : linkKind === "my" ? "/my" : linkKind === "inbox" ? "/settings/inbox" : undefined;
  const isAd = target === "region" && ad;
  const input: SendPushInput = {
    target:
      target === "user"
        ? { kind: "user", uid: uid.trim() }
        : { kind: "topic", topic: target === "all" ? TOPIC_ALL : regionTopic(region) },
    title,
    body,
    // undefined 키는 함수로 갈 때 null이 되므로 링크가 없으면 키를 빼고 보냅니다
    ...(link ? { link } : {}),
    ad: isAd,
    translate,
  };
  const preview = pushText({ title: title.trim() || "제목", body: body.trim() || "내용", ad: isAd });

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setMessage(null);
    const parsed = sendPushSchema.safeParse(input);
    if (!parsed.success) {
      setMessage({ kind: "error", text: parsed.error.issues[0]?.message ?? "입력을 확인해 주세요" });
      return;
    }
    if (isAd && isAdQuietHour(new Date())) {
      setMessage({ kind: "error", text: "광고성 알림은 밤 9시부터 아침 8시까지 보낼 수 없어요" });
      return;
    }
    const who =
      target === "all"
        ? "앱 알림을 허용한 모든 사용자"
        : target === "region"
          ? `'${REGIONS.find((r) => r.code === region)?.name}' 관심 지역 알림을 켠 사용자`
          : `사용자 ${uid.trim()}`;
    if (!window.confirm(`${who}에게 보낼까요?\n\n${preview.title}\n${preview.body}`)) return;

    setSending(true);
    try {
      const res = await sendPush(input);
      const langs = res.result === "sent" && res.languages?.length ? ` · 번역해서 함께 보냄: ${res.languages.join(", ")}` : "";
      setMessage({ kind: res.result === "sent" ? "ok" : "error", text: RESULT_LABELS[res.result] + langs });
      if (res.result === "sent") {
        setTitle("");
        setBody("");
      }
    } catch (err) {
      setMessage({ kind: "error", text: `보내지 못했어요: ${(err as Error).message}` });
    } finally {
      setSending(false);
    }
  }

  return (
    <form onSubmit={onSubmit} noValidate className="max-w-2xl space-y-5">
      <Field label="받는 사람">
        <Choice
          value={target}
          onChange={(v) => {
            setTarget(v);
            if (v !== "region") setAd(false);
          }}
          options={[
            ["all", "전체 공지"],
            ["region", "관심 지역"],
            ["user", "한 사용자"],
          ]}
        />
      </Field>
      <p className="-mt-2 text-[13px] text-text3">
        {target === "all" &&
          "알림을 허용한 모든 사용자에게 갑니다. 서비스 공지만 보내고 광고는 넣지 마세요."}
        {target === "region" && "앱 설정에서 '관심 지역 새 행사 알림'을 켠 사람에게만 갑니다 (관심 지역을 안 고른 사람은 모든 지역)."}
        {target === "user" && "앱 사용자 UID (users 문서 ID). 그 사람이 알림을 허용해 푸시 주소가 저장돼 있어야 해요."}
      </p>

      {target === "region" && (
        <Field label="지역">
          <select className={inputClass} value={region} onChange={(e) => setRegion(e.target.value)}>
            {REGIONS.map((r) => (
              <option key={r.code} value={r.code}>{r.name}</option>
            ))}
          </select>
        </Field>
      )}
      {target === "user" && (
        <Field label="사용자 UID">
          <input className={inputClass} value={uid} onChange={(e) => setUid(e.target.value)} />
        </Field>
      )}

      <Field label="제목" hint={`${title.trim().length}/${PUSH_TITLE_MAX}`}>
        <input className={inputClass} value={title} onChange={(e) => setTitle(e.target.value)} maxLength={PUSH_TITLE_MAX} />
      </Field>
      <Field label="내용" hint={`${body.trim().length}/${PUSH_BODY_MAX}`}>
        <textarea
          className={`${inputClass} h-24 py-2`}
          value={body}
          onChange={(e) => setBody(e.target.value)}
          maxLength={PUSH_BODY_MAX}
        />
      </Field>

      <Field label="누르면 열 화면">
        <Choice
          value={linkKind}
          onChange={setLinkKind}
          options={[
            ["none", "앱만 열기"],
            ["event", "행사 상세"],
            ["my", "내 캘린더"],
            ["inbox", "받은 알림"],
          ]}
        />
      </Field>
      {linkKind === "event" && (
        <Field label="행사 ID" hint="관리자 웹 행사 수정 주소를 붙여 넣어도 돼요">
          <input className={inputClass} value={eventId} onChange={(e) => setEventId(e.target.value)} />
        </Field>
      )}

      {target === "region" && (
        <label className="flex items-start gap-2 text-sm text-text2">
          <input type="checkbox" className="mt-1" checked={ad} onChange={(e) => setAd(e.target.checked)} />
          <span>
            광고성 정보예요 (협찬·홍보). 제목 앞에 &quot;(광고)&quot;, 내용 끝에 수신 거부 방법이 붙고, 밤 9시~아침 8시에는 보낼 수 없어요.
          </span>
        </label>
      )}

      <label className="flex items-start gap-2 text-sm text-text2">
        <input type="checkbox" className="mt-1" checked={translate} onChange={(e) => setTranslate(e.target.checked)} />
        <span>
          외국어 사용자에게도 자동 번역해서 보내기 (영어·일본어·중국어 간체·번체, 기계 번역).
          {target === "user" ? " 받는 사람의 앱 언어로 번역해요." : " 한국어 사용자에게는 쓴 그대로 가요."}
        </span>
      </label>

      <div className="rounded-xl border border-line bg-surface2 p-4">
        <p className="mb-1 text-[13px] text-text3">미리 보기</p>
        <p className="text-[15px] font-semibold">{preview.title}</p>
        <p className="whitespace-pre-line text-sm text-text2">{preview.body}</p>
      </div>

      {message && (
        <p className={`text-sm ${message.kind === "ok" ? "text-primary" : "text-error"}`}>{message.text}</p>
      )}
      <button
        type="submit"
        disabled={sending}
        className="h-[52px] w-full rounded-xl bg-primary text-sm font-semibold text-on-primary disabled:bg-surface2 disabled:text-text3 sm:w-48"
      >
        {sending ? "보내는 중…" : "보내기"}
      </button>
    </form>
  );
}
