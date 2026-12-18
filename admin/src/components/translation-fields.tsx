"use client";

import { I18N_LANG_LABELS, I18N_LANGS, type I18nEdits, type I18nLang } from "@shared/event-schema";

/** 저장된 번역 (events.i18n / i18nManual) */
export type StoredI18n = {
  i18n?: Partial<Record<I18nLang, { title?: string; openingHours?: string }>>;
  manual?: Partial<Record<I18nLang, boolean>>;
};

export type TranslationDraft = Record<I18nLang, { title: string; openingHours: string }>;

export function draftFrom(stored: StoredI18n | undefined): TranslationDraft {
  return Object.fromEntries(
    I18N_LANGS.map((l) => [
      l,
      { title: stored?.i18n?.[l]?.title ?? "", openingHours: stored?.i18n?.[l]?.openingHours ?? "" },
    ]),
  ) as TranslationDraft;
}

/** 처음 값과 달라진 언어만 보냄 (안 건드린 언어는 자동 번역 그대로) */
export function changedEdits(initial: TranslationDraft, now: TranslationDraft): I18nEdits | undefined {
  const out: I18nEdits = {};
  for (const l of I18N_LANGS) {
    if (initial[l].title !== now[l].title || initial[l].openingHours !== now[l].openingHours) {
      out[l] = { title: now[l].title.trim(), openingHours: now[l].openingHours.trim() || undefined };
    }
  }
  return Object.keys(out).length ? out : undefined;
}

const inputClass =
  "h-10 w-full rounded-lg border border-line bg-surface2 px-3 text-[14px] text-text1 outline-none focus:border-primary";

/**
 * ADM-01 번역 확인·수정 (다국어 2단계, 2026-12-18). 저장하면 서버가 행사명·운영 시간을 자동 번역합니다(기계 번역).
 * 고유명사가 틀리면 여기서 고치고 저장 → 그 언어는 "직접 고침"이 되어 자동 번역이 덮지 않습니다.
 * 제목을 비우고 저장하면 다시 자동 번역.
 */
export function TranslationFields({ value, onChange, stored, disabled }: {
  value: TranslationDraft;
  onChange: (next: TranslationDraft) => void;
  stored?: StoredI18n;
  disabled?: boolean;
}) {
  const hasAny = I18N_LANGS.some((l) => stored?.i18n?.[l]?.title);
  return (
    <details className="rounded-xl border border-line p-4" open={hasAny}>
      <summary className="cursor-pointer text-sm font-semibold text-text2">
        번역 (영어·일본어·중국어) {hasAny ? "" : "· 저장하면 자동으로 번역돼요"}
      </summary>
      <p className="mt-2 text-[13px] text-text3">
        기계 번역이라 브랜드·캐릭터 이름이 틀릴 수 있어요. 고친 언어는 &quot;직접 고침&quot;이 되어 다시 자동 번역되지 않아요.
        제목을 비우고 저장하면 다시 자동 번역해요.
      </p>
      <div className="mt-3 space-y-4">
        {I18N_LANGS.map((l) => (
          <div key={l} className="space-y-1.5">
            <div className="flex items-center gap-2 text-[13px] font-semibold text-text2">
              {I18N_LANG_LABELS[l]}
              {stored?.manual?.[l] ? (
                <span className="rounded bg-primary/20 px-1.5 py-0.5 text-[11px] text-primary">직접 고침</span>
              ) : stored?.i18n?.[l]?.title ? (
                <span className="rounded bg-surface2 px-1.5 py-0.5 text-[11px] text-text3">자동 번역</span>
              ) : null}
            </div>
            <input
              className={inputClass}
              placeholder="행사명"
              value={value[l].title}
              disabled={disabled}
              maxLength={120}
              onChange={(e) => onChange({ ...value, [l]: { ...value[l], title: e.target.value } })}
            />
            <input
              className={inputClass}
              placeholder="운영 시간"
              value={value[l].openingHours}
              disabled={disabled}
              maxLength={200}
              onChange={(e) => onChange({ ...value, [l]: { ...value[l], openingHours: e.target.value } })}
            />
          </div>
        ))}
      </div>
    </details>
  );
}
