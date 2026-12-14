import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { HttpsError, onCall } from "firebase-functions/https";
import { defineSecret } from "firebase-functions/params";
import { z } from "zod";
import { popupDraft } from "../../../shared/popup-draft";
import { requireAdmin } from "../lib/auth";
import { downloadImage, findPageImages, MAX_IMAGE_BYTES, storeFirstImage, storeImage } from "../lib/images";
import { searchNaverImages } from "../lib/naver";

const NAVER_CLIENT_ID = defineSecret("NAVER_CLIENT_ID");
const NAVER_CLIENT_SECRET = defineSecret("NAVER_CLIENT_SECRET");

const requestSchema = z.discriminatedUnion("kind", [
  /** 팝업 후보 묶음으로 새 행사를 만들 때 자동으로 찾기. again=true면 저장해 둔 결과 대신 새로 찾음 */
  z.object({ kind: z.literal("group"), groupId: z.string().min(1).max(64), again: z.boolean().optional() }),
  /** 이미지 주소면 그 이미지, 웹페이지 주소면 그 페이지의 대표 이미지(og:image 등) */
  z.object({ kind: z.literal("url"), url: z.string().trim().url().max(2000) }),
  /** 운영자 컴퓨터의 파일 (base64, 5MB 이하) */
  z.object({
    kind: z.literal("upload"),
    type: z.enum(["image/jpeg", "image/png", "image/webp", "image/gif"]),
    data: z.string().max(Math.ceil((MAX_IMAGE_BYTES * 4) / 3) + 4),
  }),
]);

export type PrepareImageResult = {
  /** 우리 Storage에 복사한 이미지 주소. 못 찾으면 null */
  imageUrl: string | null;
  /** 원본 주소 (업로드면 없음) */
  from?: string;
  /** 어떻게 찾았는지: 이미지 검색 / 관련 뉴스 기사의 대표 이미지 / 직접 넣은 주소 / 업로드 */
  via?: "search" | "post" | "url" | "upload";
  /** 이미지 검색을 못 쓴 이유 (API HUB에서 이미지 검색이 꺼져 있는 등) */
  searchError?: string;
};

/**
 * ADM-09 대표 이미지 준비. 어떤 경로로 온 이미지든 우리 Storage(event-images/)에 복사해 그 주소를 돌려줍니다.
 * 묶음 자동 찾기: "{브랜드 또는 행사명} 로고" 이미지 검색 → 묶음 안 뉴스 기사의 대표 이미지(og:image) 순.
 * 찾은 결과는 묶음 문서 draftImage에 저장해 다시 열 때 또 복사하지 않습니다.
 */
export const adminPrepareImage = onCall(
  { secrets: [NAVER_CLIENT_ID, NAVER_CLIENT_SECRET], timeoutSeconds: 60, memory: "512MiB" },
  async (request): Promise<PrepareImageResult> => {
    requireAdmin(request);
    const parsed = requestSchema.safeParse(request.data);
    if (!parsed.success) throw new HttpsError("invalid-argument", "요청 형식이 올바르지 않아요");
    const req = parsed.data;

    try {
      if (req.kind === "upload") {
        const bytes = Buffer.from(req.data, "base64");
        if (bytes.length === 0 || bytes.length > MAX_IMAGE_BYTES) throw new Error("5MB 이하 이미지만 올릴 수 있어요");
        return { imageUrl: await storeImage(bytes, req.type, "upload"), via: "upload" };
      }
      if (req.kind === "url") return await fromUrl(req.url);
      return await fromGroup(req.groupId, req.again ?? false);
    } catch (err) {
      if (err instanceof HttpsError) throw err;
      throw new HttpsError("failed-precondition", (err as Error).message);
    }
  },
);

/** 이미지 주소면 그대로, 아니면 페이지의 대표 이미지 */
async function fromUrl(url: string): Promise<PrepareImageResult> {
  try {
    const { bytes, type } = await downloadImage(url);
    return { imageUrl: await storeImage(bytes, type, "url"), from: url, via: "url" };
  } catch (imageErr) {
    const found = await findPageImages(url).catch(() => []);
    if (found.length === 0) throw imageErr;
    const stored = await storeFirstImage(found, "url");
    if (!stored) throw new Error("페이지에서 쓸 수 있는 이미지를 찾지 못했어요");
    return { imageUrl: stored.imageUrl, from: stored.from, via: "url" };
  }
}

async function fromGroup(groupId: string, again: boolean): Promise<PrepareImageResult> {
  const db = getFirestore();
  const ref = db.doc(`popupGroups/${groupId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "팝업 후보를 찾지 못했어요");
  const cached = snap.get("draftImage") as PrepareImageResult | undefined;
  if (cached?.imageUrl && !again) return { imageUrl: cached.imageUrl, from: cached.from, via: cached.via };

  const draft = popupDraft({ title: snap.get("title") ?? "", tokens: snap.get("tokens") ?? [] });
  const result: PrepareImageResult = { imageUrl: null };

  // 1) 로고 이미지 검색
  const keys = { id: NAVER_CLIENT_ID.value(), secret: NAVER_CLIENT_SECRET.value() };
  try {
    const links = await searchNaverImages(draft.imageQuery, keys);
    // 다시 찾기면 지난번 이미지는 건너뜀
    const stored = await storeFirstImage(links.filter((l) => l !== cached?.from), `group-${groupId}`);
    if (stored) Object.assign(result, { imageUrl: stored.imageUrl, from: stored.from, via: "search" });
  } catch (err) {
    result.searchError = (err as Error).message;
    logger.info("image search unavailable", { groupId, error: result.searchError });
  }

  // 2) 묶음 안 뉴스 기사의 대표 이미지 (최근 기사 먼저, 최대 4개). 블로그 사진은 개인 저작물이라 쓰지 않음
  if (!result.imageUrl) {
    const posts = await db.collection("popupCandidates").where("groupId", "==", groupId).limit(30).get();
    const urls = posts.docs
      .filter((d) => d.get("channel") === "naver_news")
      .map((d) => ({ url: d.get("url") as string, at: (d.get("postedAt") as string) ?? "" }))
      .sort((a, b) => b.at.localeCompare(a.at))
      .map((p) => p.url)
      .slice(0, 4);
    for (const url of urls) {
      const found = (await findPageImages(url).catch(() => [])).filter((f) => f !== cached?.from);
      const stored = await storeFirstImage(found, `group-${groupId}`);
      if (stored) {
        Object.assign(result, { imageUrl: stored.imageUrl, from: stored.from, via: "post" });
        break;
      }
    }
  }

  if (result.imageUrl) await ref.update({ draftImage: { ...result, at: FieldValue.serverTimestamp() } });
  return result;
}
