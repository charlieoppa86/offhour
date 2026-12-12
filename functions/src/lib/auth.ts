import { HttpsError, type CallableRequest } from "firebase-functions/https";

/** 관리자 호출 공통: admin 클레임이 없으면 permission-denied (api.md 5-2). 관리자 UID를 돌려줍니다. */
export function requireAdmin(request: CallableRequest): string {
  if (!request.auth) throw new HttpsError("unauthenticated", "로그인이 필요해요");
  if (request.auth.token.admin !== true) throw new HttpsError("permission-denied", "관리자 권한이 없어요");
  return request.auth.uid;
}
