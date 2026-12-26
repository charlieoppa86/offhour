import { z } from "zod";
import regionsData from "./regions.json";
import { validGenres } from "./event-genres";

const REGION_CODES = regionsData.regions.map((r) => r.code) as [string, ...string[]];

/**
 * ADM-01 adminSaveEvent 입력 (db.md 2-1 events 중 사람이 입력하는 필드).
 * months·searchTokens·geo·source·createdAt 등은 서버가 채웁니다.
 * 관리자 웹(폼 검사)과 Cloud Functions(adminSaveEvent 서버 검사)가 이 파일 하나를 함께 씁니다.
 */
const ymd = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "YYYY-MM-DD 형식으로 입력해 주세요");
const optionalUrl = z
  .string()
  .trim()
  .refine((v) => v === "" || /^https?:\/\//.test(v), "http:// 또는 https:// 로 시작해야 해요")
  .transform((v) => v || undefined);
const optionalText = z
  .string()
  .trim()
  .transform((v) => v || undefined);

export const EVENT_STATUSES = ["published", "hidden", "deleted"] as const;

/** 행사 종류 (db.md 2-1). fair = 소비자용 박람회 (2026-12-16 추가, 기업용 산업 전시는 넣지 않음) */
export const EVENT_CATEGORIES = ["exhibition", "popup", "fair"] as const;
export type EventCategory = (typeof EVENT_CATEGORIES)[number];
export type EventStatus = (typeof EVENT_STATUSES)[number];

/**
 * 입장 방식·입장료 (2026-12-18, db.md 2-1). 팝업을 고를 때 가장 많이 찾는 정보라 목록 카드 표시·필터에 씀.
 * 모르면 비워 둠("" → 없음). 앱은 값이 없으면 아무것도 보이지 않음.
 */
export const EVENT_ENTRIES = ["walk_in", "reservation", "reservation_preferred"] as const;
export type EventEntry = (typeof EVENT_ENTRIES)[number];
export const EVENT_ENTRY_LABELS: Record<EventEntry, string> = {
  walk_in: "현장 입장",
  reservation: "예약 필수",
  reservation_preferred: "예약 우선 (현장 입장 가능)",
};
export const EVENT_ADMISSIONS = ["free", "paid"] as const;
export type EventAdmission = (typeof EVENT_ADMISSIONS)[number];
export const EVENT_ADMISSION_LABELS: Record<EventAdmission, string> = { free: "무료", paid: "유료" };

const optionalEnum = <T extends readonly [string, ...string[]]>(values: T) =>
  z
    .union([z.enum(values), z.literal("")])
    .optional()
    .transform((v) => (v ? v : undefined));

export const eventInputSchema = z
  .object({
    title: z.string().trim().min(1, "행사명을 입력해 주세요").max(80, "80자 이내로 입력해 주세요"),
    brand: optionalText,
    category: z.enum(EVENT_CATEGORIES),
    region: z.enum(REGION_CODES, { error: "지역을 골라 주세요" }),
    startDate: ymd,
    endDate: ymd,
    openingHours: optionalText,
    address: z.string().trim().min(1, "주소를 입력해 주세요"),
    imageUrl: optionalUrl,
    officialUrl: optionalUrl,
    sourceName: z.string().trim().min(1, "정보 출처를 입력해 주세요"),
    entry: optionalEnum(EVENT_ENTRIES),
    admission: optionalEnum(EVENT_ADMISSIONS),
    /** 관심 분류 (앱 홈 칩, 2026-12-26, event-genres.ts). 종류에 없는 값은 버림 */
    genres: z.array(z.string()).max(10).optional(),
  })
  .transform((v) => ({ ...v, genres: validGenres(v.category, v.genres ?? []) }))
  .refine((v) => v.endDate >= v.startDate, {
    path: ["endDate"],
    message: "종료일은 시작일과 같거나 뒤여야 해요",
  });

/** 폼 입력값 (모두 문자열) */
export type EventFormValues = z.input<typeof eventInputSchema>;
/** 서버로 보내는 값 */
export type EventInput = z.output<typeof eventInputSchema>;

export const emptyEventForm: EventFormValues = {
  title: "",
  brand: "",
  category: "popup",
  region: "",
  startDate: "",
  endDate: "",
  openingHours: "",
  address: "",
  imageUrl: "",
  officialUrl: "",
  sourceName: "",
  entry: "",
  admission: "",
  genres: [],
};

/**
 * 행사 정보 번역 언어 (다국어 2단계, 2026-12-18). 앱 언어 이름과 같은 키. 원문은 한국어.
 * 관리자가 고쳐서 보내는 번역 (ADM-01 i18n): 보낸 언어는 "직접 고침"(i18nManual)으로 저장되어 자동 번역이 덮지 않음.
 * 제목을 비워 보내면 직접 고침을 풀고 다시 자동 번역.
 */
export const I18N_LANGS = ["en", "ja", "zh", "zh_Hant"] as const;
export type I18nLang = (typeof I18N_LANGS)[number];
export const I18N_LANG_LABELS: Record<I18nLang, string> = { en: "영어", ja: "일본어", zh: "중국어 간체", zh_Hant: "중국어 번체" };

const i18nEditSchema = z.object({
  title: z.string().trim().max(120, "120자 이내로 입력해 주세요"),
  openingHours: z
    .string()
    .trim()
    .max(200)
    .transform((v) => v || undefined)
    .optional(),
});
export const i18nEditsSchema = z.partialRecord(z.enum(I18N_LANGS), i18nEditSchema);
export type I18nEdits = z.infer<typeof i18nEditsSchema>;

/** db.md 2-7 submissions.status */
export const SUBMISSION_STATUSES = ["pending", "registered", "rejected"] as const;
export type SubmissionStatus = (typeof SUBMISSION_STATUSES)[number];

/**
 * ADM-05 adminResolveSubmission 입력. 관리자 웹과 Cloud Functions가 함께 씁니다.
 * 등록됨이면 연결할 행사 ID가 필요합니다 (제보자에게 보낼 알림이 그 행사를 가리킴).
 */
export const resolveSubmissionSchema = z.discriminatedUnion("status", [
  z.object({
    submissionId: z.string().min(1),
    status: z.literal("registered"),
    eventId: z.string().trim().min(1, "행사 ID를 입력해 주세요"),
  }),
  z.object({
    submissionId: z.string().min(1),
    status: z.literal("rejected"),
  }),
]);
export type ResolveSubmissionInput = z.infer<typeof resolveSubmissionSchema>;
