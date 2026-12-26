"use client";

import { getFunctions, httpsCallable } from "firebase/functions";
import { useState, type ReactNode } from "react";
import {
  EVENT_ADMISSION_LABELS,
  EVENT_ADMISSIONS,
  EVENT_ENTRIES,
  EVENT_ENTRY_LABELS,
  emptyEventForm,
  eventInputSchema,
  type EventFormValues,
} from "@shared/event-schema";
import { EVENT_GENRE_LABELS, EVENT_GENRES, eventGenres, type EventGenre } from "@shared/event-genres";
import { ImageField } from "@/components/image-field";
import { changedEdits, draftFrom, TranslationFields, type StoredI18n } from "@/components/translation-fields";
import { FUNCTIONS_REGION, getFirebaseApp } from "@/lib/firebase";
import { CATEGORIES, REGIONS } from "@/lib/regions";

type Errors = Partial<Record<keyof EventFormValues, string>>;

/** ADM-01 결과 (functions/src/admin/events.ts SaveResult) */
type SaveResult = {
  eventId: string;
  geo: "ok" | "not-found" | "failed" | "no-key" | "unchanged";
  suggestedRegion?: string | null;
};

/** 좌표 변환(EXT-04) 결과 안내. 저장은 이미 끝났으니 확인만 부탁합니다. */
function geoNote({ geo, suggestedRegion }: SaveResult): string {
  if (geo === "not-found") return "주소를 지도에서 찾지 못했어요. 주소를 확인해 주세요";
  if (geo === "failed") return "좌표 변환에 실패했어요 (다시 저장하면 재시도)";
  if (geo === "no-key") return "카카오 키가 없어 좌표 변환을 건너뛰었어요";
  if (suggestedRegion === null) return "주소가 11개 지역 밖이에요. 지역을 확인해 주세요";
  if (suggestedRegion) {
    const name = REGIONS.find((r) => r.code === suggestedRegion)?.name ?? suggestedRegion;
    return `주소로 보면 '${name}' 지역이에요. 지역을 확인해 주세요`;
  }
  return "";
}

const inputClass =
  "h-11 w-full rounded-xl border border-line bg-surface2 px-3 text-[15px] text-text1 outline-none focus:border-primary";

function Field({ label, error, required, children }: {
  label: string;
  error?: string;
  required?: boolean;
  children: ReactNode;
}) {
  return (
    <label className="block">
      <span className="mb-1.5 block text-sm font-semibold text-text2">
        {label}
        {required && <span className="text-primary"> *</span>}
      </span>
      {children}
      {error && <span className="mt-1 block text-[13px] text-error">{error}</span>}
    </label>
  );
}

/**
 * 행사 등록·수정 폼. 저장은 반드시 ADM-01 adminSaveEvent 함수로만 합니다
 * (월 묶음 calendars 재생성이 함수 안에 있음, docs/api.md 4-2절).
 */
export function EventForm({ eventId, initial = emptyEventForm, initialI18n, onSaved, autoImageGroupId, autoImageUrl }: {
  eventId?: string;
  initial?: EventFormValues;
  /** 저장된 번역 (수정 화면). 새 행사면 없음 */
  initialI18n?: StoredI18n;
  /** 팝업 후보 묶음으로 시작했으면 그 묶음 ID: 대표 이미지가 비어 있을 때 자동으로 찾아 넣습니다 */
  autoImageGroupId?: string;
  /** 박람회 후보로 시작했으면 전시장 포스터 주소: 대표 이미지가 비어 있을 때 복사해 넣습니다 */
  autoImageUrl?: string;
  /** 저장 직후 할 일 (예: 제보 처리). 돌려준 문구를 저장 안내 뒤에 붙입니다. 실패하면 오류로 보여 줍니다. */
  onSaved?: (eventId: string) => Promise<string | void>;
}) {
  const [values, setValues] = useState<EventFormValues>(initial);
  const [i18nStart] = useState(() => draftFrom(initialI18n));
  const [i18nDraft, setI18nDraft] = useState(i18nStart);
  const [errors, setErrors] = useState<Errors>({});
  const [saving, setSaving] = useState(false);
  const [message, setMessage] = useState<{ kind: "ok" | "error"; text: string } | null>(null);

  // 관심 분류: 새 행사·분류가 없던 행사는 제목·주소로 자동 (고르기 전까지 제목을 고치면 따라 바뀜),
  // 한 번 누르면 그 뒤로는 고른 값 그대로 (2026-12-26)
  const [genresAuto, setGenresAuto] = useState(() => !eventId || !Array.isArray(initial.genres));
  const genres: readonly string[] = genresAuto
    ? eventGenres(values.category, values.title, values.address)
    : (values.genres ?? []);
  const toggleGenre = (g: EventGenre) => {
    setGenresAuto(false);
    setValues((v) => ({ ...v, genres: genres.includes(g) ? genres.filter((x) => x !== g) : [...genres, g] }));
  };
  const withGenres = (v: EventFormValues): EventFormValues => ({ ...v, genres: [...genres] });

  const set = (key: keyof EventFormValues) =>
    (e: { target: { value: string } }) => setValues((v) => ({ ...v, [key]: e.target.value }));

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    setMessage(null);
    const parsed = eventInputSchema.safeParse(withGenres(values));
    if (!parsed.success) {
      const next: Errors = {};
      for (const issue of parsed.error.issues) {
        const key = issue.path[0] as keyof EventFormValues;
        next[key] ??= issue.message;
      }
      setErrors(next);
      return;
    }
    setErrors({});

    const app = getFirebaseApp();
    if (!app) return;
    setSaving(true);
    try {
      const save = httpsCallable<{ eventId?: string; event: EventFormValues; i18n?: ReturnType<typeof changedEdits> }, SaveResult>(
        getFunctions(app, FUNCTIONS_REGION),
        "adminSaveEvent",
      );
      // 폼 값(모두 문자열)을 그대로 보내고 서버가 같은 규칙으로 다시 검사합니다.
      // 검사 결과(빈 칸 → undefined)를 보내면 SDK가 null로 바꿔 서버 검사에 걸리고, 새 행사에 eventId: null도 같은 문제 (2026-12-14)
      // 번역은 고친 언어만 보냄 (없으면 키 자체를 빼서 null로 가지 않게)
      const i18n = changedEdits(i18nStart, i18nDraft);
      const res = await save({ ...(eventId ? { eventId } : {}), event: withGenres(values), ...(i18n ? { i18n } : {}) });
      const saved = [`저장했어요 (${res.data.eventId})`, geoNote(res.data)].filter(Boolean).join(" · ");
      setMessage({ kind: "ok", text: saved });
      if (onSaved) {
        try {
          const extra = await onSaved(res.data.eventId);
          if (extra) setMessage({ kind: "ok", text: `${saved} · ${extra}` });
        } catch (err) {
          setMessage({
            kind: "error",
            text: `행사는 저장했지만 (${res.data.eventId}) 다음 단계에 실패했어요: ${(err as Error).message}`,
          });
        }
      }
    } catch (err) {
      setMessage({ kind: "error", text: `저장하지 못했어요: ${(err as Error).message}` });
    } finally {
      setSaving(false);
    }
  }

  return (
    <form onSubmit={onSubmit} noValidate className="max-w-2xl space-y-5">
      <Field label="행사명" required error={errors.title}>
        <input className={inputClass} value={values.title} onChange={set("title")} maxLength={80} />
      </Field>

      <div className="grid gap-5 sm:grid-cols-2">
        <Field label="종류" required error={errors.category}>
          <div className="flex gap-2">
            {CATEGORIES.map((c) => (
              <button
                key={c.code}
                type="button"
                onClick={() => setValues((v) => ({ ...v, category: c.code }))}
                className={`h-11 flex-1 rounded-full border text-sm font-semibold ${
                  values.category === c.code
                    ? "border-primary bg-primary text-on-primary"
                    : "border-line text-text2"
                }`}
              >
                {c.name}
              </button>
            ))}
          </div>
        </Field>
        <Field label="지역" required error={errors.region}>
          <select className={inputClass} value={values.region} onChange={set("region")}>
            <option value="">선택</option>
            {REGIONS.map((r) => (
              <option key={r.code} value={r.code}>{r.name}</option>
            ))}
          </select>
        </Field>
      </div>

      <div className="grid gap-5 sm:grid-cols-2">
        <Field label="시작일" required error={errors.startDate}>
          <input type="date" className={inputClass} value={values.startDate} onChange={set("startDate")} />
        </Field>
        <Field label="종료일" required error={errors.endDate}>
          <input type="date" className={inputClass} value={values.endDate} onChange={set("endDate")} />
        </Field>
      </div>

      <Field label="주소 (도로명)" required error={errors.address}>
        <input className={inputClass} value={values.address} onChange={set("address")} />
      </Field>
      <Field label="운영 시간" error={errors.openingHours}>
        <input className={inputClass} value={values.openingHours} onChange={set("openingHours")} placeholder="11:00~20:00 (월 휴무)" />
      </Field>
      <div className="grid gap-5 sm:grid-cols-2">
        <Field label="입장 방식 (모르면 비워 두기)" error={errors.entry}>
          <select className={inputClass} value={values.entry ?? ""} onChange={set("entry")}>
            <option value="">모름</option>
            {EVENT_ENTRIES.map((e) => (
              <option key={e} value={e}>{EVENT_ENTRY_LABELS[e]}</option>
            ))}
          </select>
        </Field>
        <Field label="입장료" error={errors.admission}>
          <select className={inputClass} value={values.admission ?? ""} onChange={set("admission")}>
            <option value="">모름</option>
            {EVENT_ADMISSIONS.map((a) => (
              <option key={a} value={a}>{EVENT_ADMISSION_LABELS[a]}</option>
            ))}
          </select>
        </Field>
      </div>
      <Field
        label={`관심 분류 (앱 홈 칩, 여러 개 가능${genresAuto ? " · 제목으로 자동 선택됨" : ""})`}
        error={errors.genres}
      >
        <div className="flex flex-wrap gap-2">
          {(EVENT_GENRES[values.category] as readonly EventGenre[]).map((g) => (
            <button
              key={g}
              type="button"
              aria-pressed={genres.includes(g)}
              onClick={() => toggleGenre(g)}
              className={`h-9 rounded-full border px-3 text-[13px] font-semibold ${
                genres.includes(g) ? "border-primary bg-primary text-on-primary" : "border-line text-text2"
              }`}
            >
              {(EVENT_GENRE_LABELS[values.category] as Record<string, string>)[g]}
            </button>
          ))}
        </div>
        {genres.length === 0 && <p className="mt-1 text-xs text-text3">고르지 않으면 앱 홈 &ldquo;전체&rdquo;에서만 보여요</p>}
      </Field>
      <Field label="브랜드·주최" error={errors.brand}>
        <input className={inputClass} value={values.brand} onChange={set("brand")} />
      </Field>
      <ImageField
        value={values.imageUrl ?? ""}
        onChange={(url) => setValues((v) => ({ ...v, imageUrl: url }))}
        error={errors.imageUrl}
        autoGroupId={autoImageGroupId}
        autoUrl={autoImageUrl}
      />
      <Field label="공식 페이지 URL" error={errors.officialUrl}>
        <input type="url" className={inputClass} value={values.officialUrl} onChange={set("officialUrl")} />
      </Field>
      <Field label="정보 출처 (앱에 표시)" required error={errors.sourceName}>
        <input className={inputClass} value={values.sourceName} onChange={set("sourceName")} placeholder="브랜드 공식 인스타그램" />
      </Field>

      <TranslationFields value={i18nDraft} onChange={setI18nDraft} stored={initialI18n} disabled={saving} />
      {message && (
        <p className={`text-sm ${message.kind === "ok" ? "text-primary" : "text-error"}`}>{message.text}</p>
      )}
      <button
        type="submit"
        disabled={saving}
        className="h-[52px] w-full rounded-xl bg-primary text-sm font-semibold text-on-primary disabled:bg-surface2 disabled:text-text3 sm:w-48"
      >
        {saving ? "저장 중…" : eventId ? "수정 저장" : "등록"}
      </button>
    </form>
  );
}
