import { getFunctions, httpsCallable } from "firebase/functions";
import { FUNCTIONS_REGION, getFirebaseApp } from "@/lib/firebase";

/** ADM-09 adminPrepareImage 요청 (functions/src/admin/images.ts) */
export type PrepareImageRequest =
  | { kind: "group"; groupId: string; again?: boolean }
  | { kind: "url"; url: string }
  | { kind: "upload"; type: string; data: string };

export type PrepareImageResult = {
  imageUrl: string | null;
  from?: string;
  via?: "search" | "post" | "url" | "upload";
  searchError?: string;
};

export const MAX_UPLOAD_BYTES = 5 * 1024 * 1024;
export const UPLOAD_TYPES = ["image/jpeg", "image/png", "image/webp", "image/gif"];

export const VIA_LABELS: Record<NonNullable<PrepareImageResult["via"]>, string> = {
  search: "로고 이미지 검색",
  post: "관련 뉴스 기사의 대표 이미지",
  url: "넣은 주소",
  upload: "올린 파일",
};

/** 어떤 이미지든 우리 저장소(Storage)에 복사하고 그 주소를 받습니다 */
export async function prepareImage(req: PrepareImageRequest): Promise<PrepareImageResult> {
  const app = getFirebaseApp();
  if (!app) throw new Error("Firebase 설정이 필요해요");
  const call = httpsCallable<PrepareImageRequest, PrepareImageResult>(
    getFunctions(app, FUNCTIONS_REGION),
    "adminPrepareImage",
    { timeout: 70_000 },
  );
  return (await call(req)).data;
}

/** 파일 → base64 (data: 머리 없이) */
export function fileToBase64(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result).replace(/^data:[^,]*,/, ""));
    reader.onerror = () => reject(new Error("파일을 읽지 못했어요"));
    reader.readAsDataURL(file);
  });
}
