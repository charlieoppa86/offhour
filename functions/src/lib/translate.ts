import { applicationDefault } from "firebase-admin/app";

/**
 * 행사 정보 기계 번역 (다국어 2단계, 2026-12-18). Google Cloud Translation v2 (생성형 AI 아님).
 * 함수의 서비스 계정 권한으로 부르므로 API 키가 없습니다. 비용: 월 50만 자 무료, 오프아워는 월 수만 자.
 *
 * 저장 모양 (db.md 2-1): events.i18n.{en,ja,zh,zh_Hant} = { title, openingHours? },
 * events.i18nManual.{lang} = true 이면 관리자가 고친 번역이라 자동 번역이 덮지 않음.
 * 앱의 언어 이름(lib/l10n의 localeName)과 같은 키를 씁니다.
 */
export const I18N_LANGS = ["en", "ja", "zh", "zh_Hant"] as const;
export type I18nLang = (typeof I18N_LANGS)[number];

/** 앱 언어 → 번역 API 언어 코드 */
const API_TARGET: Record<I18nLang, string> = { en: "en", ja: "ja", zh: "zh-CN", zh_Hant: "zh-TW" };

export type I18nText = { title: string; openingHours?: string };
export type I18n = Partial<Record<I18nLang, I18nText>>;
export type I18nManual = Partial<Record<I18nLang, boolean>>;

/** 여러 문장을 한 언어로. 결과는 입력과 같은 순서 */
export type Translator = (texts: string[], target: I18nLang) => Promise<string[]>;

const ENDPOINT = "https://translation.googleapis.com/language/translate/v2";
/** API 한 번에 보낼 수 있는 문장 수 */
const BATCH = 100;

export function googleTranslator(): Translator {
  const credential = applicationDefault();
  return async (texts, target) => {
    if (texts.length === 0) return [];
    const { access_token: token } = await credential.getAccessToken();
    const out: string[] = [];
    for (let i = 0; i < texts.length; i += BATCH) {
      const res = await fetch(ENDPOINT, {
        method: "POST",
        headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ q: texts.slice(i, i + BATCH), source: "ko", target: API_TARGET[target], format: "text" }),
        signal: AbortSignal.timeout(20_000),
      });
      if (!res.ok) throw new Error(`번역 실패 HTTP ${res.status}: ${(await res.text()).slice(0, 200)}`);
      const body = (await res.json()) as { data?: { translations?: { translatedText?: string }[] } };
      const got = body.data?.translations?.map((t) => t.translatedText ?? "") ?? [];
      if (got.length !== Math.min(BATCH, texts.length - i)) throw new Error("번역 결과 개수가 맞지 않아요");
      out.push(...got);
    }
    return out;
  };
}

export type SourceText = { title: string; openingHours?: string };

/**
 * 행사 하나의 번역 만들기. 관리자가 고친 언어(manual)는 그대로 두고 나머지 언어만 번역합니다.
 * 운영 시간이 없으면 openingHours 없이.
 */
export async function translateEvent(
  src: SourceText,
  translate: Translator,
  existing: I18n = {},
  manual: I18nManual = {},
): Promise<I18n> {
  const texts = [src.title, ...(src.openingHours ? [src.openingHours] : [])];
  const out: I18n = {};
  for (const lang of I18N_LANGS) {
    if (manual[lang] && existing[lang]) {
      out[lang] = existing[lang];
      continue;
    }
    const [title, openingHours] = await translate(texts, lang);
    out[lang] = { title: title.trim() || src.title, ...(src.openingHours && openingHours ? { openingHours: openingHours.trim() } : {}) };
  }
  return out;
}

/** 여러 행사를 언어마다 한 번씩 묶어서 번역 (예약 작업용, API 호출 수를 줄임) */
export async function translateMany(
  items: { id: string; src: SourceText; existing?: I18n; manual?: I18nManual }[],
  translate: Translator,
): Promise<Map<string, I18n>> {
  const result = new Map<string, I18n>(items.map((it) => [it.id, {}]));
  for (const lang of I18N_LANGS) {
    const todo = items.filter((it) => !(it.manual?.[lang] && it.existing?.[lang]));
    for (const it of items) if (it.manual?.[lang] && it.existing?.[lang]) result.get(it.id)![lang] = it.existing[lang];
    const texts = todo.flatMap((it) => [it.src.title, ...(it.src.openingHours ? [it.src.openingHours] : [])]);
    const got = await translate(texts, lang);
    let k = 0;
    for (const it of todo) {
      const title = got[k++]?.trim() || it.src.title;
      const hours = it.src.openingHours ? got[k++]?.trim() : undefined;
      result.get(it.id)![lang] = { title, ...(hours ? { openingHours: hours } : {}) };
    }
  }
  return result;
}

/** 번역된 제목들 (검색어·월 묶음용) */
export function i18nTitles(i18n: I18n | undefined): Partial<Record<I18nLang, string>> {
  const out: Partial<Record<I18nLang, string>> = {};
  for (const lang of I18N_LANGS) if (i18n?.[lang]?.title) out[lang] = i18n[lang]!.title;
  return out;
}
