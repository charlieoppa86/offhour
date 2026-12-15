import { z } from "zod";
import regionsData from "./regions.json";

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
  })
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
};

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
