import { z } from "zod";
import { REGION_CODES } from "./regions";

/**
 * ADM-01 adminSaveEvent 입력 (db.md 2-1 events 중 사람이 입력하는 필드).
 * months·searchTokens·geo·source·createdAt 등은 서버가 채웁니다.
 * TODO: functions/ 를 만들면 이 스키마를 함께 쓰도록 shared 패키지로 옮깁니다.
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

export const eventInputSchema = z
  .object({
    title: z.string().trim().min(1, "행사명을 입력해 주세요").max(80, "80자 이내로 입력해 주세요"),
    brand: optionalText,
    category: z.enum(["exhibition", "popup"]),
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
