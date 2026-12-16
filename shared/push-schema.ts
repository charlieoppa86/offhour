import { z } from "zod";
import regionsData from "./regions.json";

/**
 * ADM-10 푸시 발송 입력 (관리자 웹과 Cloud Functions가 함께 씁니다).
 * 앱의 받는 쪽 규칙은 lib/features/push/push_message.dart 와 같습니다.
 */

/** 앱 안에서 열 수 있는 화면. 앱도 같은 모양만 엽니다 (push_message.dart `_linkPattern`). */
export const PUSH_LINK_PATTERN =
  /^\/(home|my|settings\/notifications|settings\/inbox|event\/[A-Za-z0-9_-]{1,128})$/;

/** 모든 사용자 공지 토픽 (광고 금지) */
export const TOPIC_ALL = "all";
/** 관심 지역 새 행사 토픽 (사용자가 "관심 지역 새 행사 알림"을 켰을 때만 구독 = 광고성 정보 사전 동의) */
export const regionTopic = (code: string) => `region-${code}`;

const REGION_TOPICS = regionsData.regions.map((r) => regionTopic(r.code));
export const PUSH_TOPICS = [TOPIC_ALL, ...REGION_TOPICS] as [string, ...string[]];

export const PUSH_TITLE_MAX = 40;
export const PUSH_BODY_MAX = 120;

/** 광고성 정보 표시 (정보통신망법 제50조): 제목 앞 "(광고)", 내용 끝 수신 거부 방법 */
export const AD_PREFIX = "(광고) ";
export const AD_OPT_OUT = "\n수신거부: 앱 설정 > 알림 > 관심 지역 새 행사 알림 끄기";

/** 광고성 푸시를 보낼 수 없는 밤 시간 (서울 21시~다음 날 8시, 별도 동의 없음) */
export function isAdQuietHour(now: Date): boolean {
  const hour = (now.getUTCHours() + 9) % 24;
  return hour >= 21 || hour < 8;
}

export const sendPushSchema = z
  .object({
    target: z.discriminatedUnion("kind", [
      z.object({ kind: z.literal("topic"), topic: z.enum(PUSH_TOPICS, { error: "받을 대상을 골라 주세요" }) }),
      z.object({
        kind: z.literal("user"),
        uid: z.string().trim().regex(/^[A-Za-z0-9]{10,128}$/, "사용자 UID를 확인해 주세요"),
      }),
    ]),
    title: z.string().trim().min(1, "제목을 입력해 주세요").max(PUSH_TITLE_MAX, `제목은 ${PUSH_TITLE_MAX}자까지예요`),
    body: z.string().trim().min(1, "내용을 입력해 주세요").max(PUSH_BODY_MAX, `내용은 ${PUSH_BODY_MAX}자까지예요`),
    // 관리자 웹의 Functions SDK는 값이 undefined인 키를 null로 바꿔 보냅니다 → null도 "없음"으로 받음
    link: z
      .string()
      .trim()
      .regex(PUSH_LINK_PATTERN, "열 화면 주소를 확인해 주세요")
      .nullish()
      .transform((v) => v ?? undefined),
    ad: z.boolean().default(false),
  })
  .refine((v) => !v.ad || (v.target.kind === "topic" && v.target.topic !== TOPIC_ALL), {
    message: "광고성 알림은 관심 지역 알림을 켠 사람(지역 토픽)에게만 보낼 수 있어요",
    path: ["ad"],
  });

export type SendPushInput = z.input<typeof sendPushSchema>;
export type SendPushRequest = z.output<typeof sendPushSchema>;

/** 실제로 보낼 제목·내용 (광고면 표시를 붙임) */
export function pushText(input: Pick<SendPushRequest, "title" | "body" | "ad">) {
  return input.ad
    ? { title: AD_PREFIX + input.title, body: input.body + AD_OPT_OUT }
    : { title: input.title, body: input.body };
}

export type SendPushResult =
  | { result: "sent"; messageId: string }
  /** 그 사용자가 알림을 허용하지 않았거나 주소가 없음 */
  | { result: "no-device" }
  /** 주소가 더 이상 유효하지 않아 지웠음 */
  | { result: "stale" };
