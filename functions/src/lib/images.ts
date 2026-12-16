import { randomUUID } from "node:crypto";
import { lookup } from "node:dns/promises";
import { isIP } from "node:net";
import { getStorage } from "firebase-admin/storage";
import { optimizeImage } from "./image-optimize";

/**
 * 대표 이미지 가져오기·저장 (ADM-09). 바깥 이미지를 그대로 링크하면 원본 사이트가 바뀌거나 막을 때 깨지므로
 * 우리 Storage(`event-images/`)에 복사해 두고 그 주소를 씁니다. 관리자만 부르는 함수에서만 씁니다.
 *
 * 관리자가 넣은 URL을 서버가 대신 여는 것이라, 내부 주소(사설 IP·localhost·메타데이터 서버)는 열지 않습니다.
 */

export const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
/** 이보다 작으면 사이트 아이콘(favicon)이라 대표 이미지로 쓰지 않음 */
export const MIN_IMAGE_BYTES = 8 * 1024;
const MAX_HTML_BYTES = 1024 * 1024;
const TIMEOUT_MS = 10_000;
const MAX_REDIRECTS = 3;
const UA = "Mozilla/5.0 (compatible; OffhourAdmin/1.0)";

/** 사설·예약 주소인지 (SSRF 방지) */
export function isPrivateAddress(ip: string): boolean {
  if (isIP(ip) === 4) {
    const [a, b] = ip.split(".").map(Number);
    return (
      a === 0 || a === 10 || a === 127 || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) ||
      (a === 192 && b === 168) || (a === 100 && b >= 64 && b <= 127) || a >= 224
    );
  }
  const v = ip.toLowerCase();
  if (v.startsWith("::ffff:")) return isPrivateAddress(v.slice(7));
  return v === "::" || v === "::1" || v.startsWith("fc") || v.startsWith("fd") || v.startsWith("fe80");
}

async function assertPublicUrl(raw: string): Promise<URL> {
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    throw new Error("주소 형식이 올바르지 않아요");
  }
  if (url.protocol !== "https:" && url.protocol !== "http:") throw new Error("http(s) 주소만 열 수 있어요");
  const host = url.hostname.replace(/^\[|\]$/g, "");
  const addrs = isIP(host) ? [{ address: host }] : await lookup(host, { all: true });
  if (addrs.length === 0 || addrs.some((a) => isPrivateAddress(a.address))) throw new Error("열 수 없는 주소예요");
  return url;
}

/** 리디렉션을 직접 따라가며 주소마다 검사 */
async function safeFetch(raw: string, accept: string): Promise<{ res: Response; url: URL }> {
  let url = await assertPublicUrl(raw);
  for (let i = 0; i <= MAX_REDIRECTS; i++) {
    const res = await fetch(url, {
      redirect: "manual",
      headers: { "User-Agent": UA, Accept: accept },
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    const next = res.status >= 300 && res.status < 400 ? res.headers.get("location") : null;
    if (!next) return { res, url };
    url = await assertPublicUrl(new URL(next, url).toString());
  }
  throw new Error("리디렉션이 너무 많아요");
}

async function readCapped(res: Response, max: number): Promise<Buffer> {
  const declared = Number(res.headers.get("content-length") ?? 0);
  if (declared > max) throw new Error("파일이 너무 커요");
  const reader = res.body?.getReader();
  if (!reader) return Buffer.alloc(0);
  const chunks: Uint8Array[] = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > max) {
      await reader.cancel();
      throw new Error("파일이 너무 커요");
    }
    chunks.push(value);
  }
  return Buffer.concat(chunks);
}

const EXT: Record<string, string> = {
  "image/jpeg": "jpg",
  "image/png": "png",
  "image/webp": "webp",
  "image/gif": "gif",
};

/** 이미지 하나 받기 (image/* 만, 5MB 이하) */
export async function downloadImage(raw: string): Promise<{ bytes: Buffer; type: string }> {
  const { res } = await safeFetch(raw, "image/*");
  if (!res.ok) throw new Error(`이미지를 받지 못했어요 (${res.status})`);
  const type = (res.headers.get("content-type") ?? "").split(";")[0].trim().toLowerCase();
  if (!EXT[type]) throw new Error("이미지 파일이 아니에요");
  const bytes = await readCapped(res, MAX_IMAGE_BYTES);
  if (bytes.length < MIN_IMAGE_BYTES) throw new Error("이미지가 너무 작아요 (아이콘 같은 파일)");
  return { bytes, type };
}

/** HTML 안의 대표 이미지 후보: og:image → twitter:image → apple-touch-icon → icon (상대 주소는 절대 주소로) */
export function pageImageCandidates(html: string, base: string): string[] {
  const head = html.slice(0, 200_000);
  const attr = (tag: string, name: string) => tag.match(new RegExp(`${name}\\s*=\\s*["']([^"']+)["']`, "i"))?.[1];
  const metas = head.match(/<meta\b[^>]*>/gi) ?? [];
  const links = head.match(/<link\b[^>]*>/gi) ?? [];
  const meta = (key: string) =>
    metas.filter((m) => (attr(m, "property") ?? attr(m, "name"))?.toLowerCase() === key).map((m) => attr(m, "content"));
  const link = (rel: string) =>
    links.filter((l) => attr(l, "rel")?.toLowerCase().split(/\s+/).includes(rel)).map((l) => attr(l, "href"));
  const found = [...meta("og:image"), ...meta("og:image:url"), ...meta("twitter:image"), ...link("apple-touch-icon"), ...link("icon")];
  const out: string[] = [];
  for (const f of found) {
    if (!f) continue;
    try {
      const abs = new URL(f.replace(/&amp;/g, "&"), base).toString();
      if (/^https?:/.test(abs) && !out.includes(abs)) out.push(abs);
    } catch {
      // 잘못된 주소는 건너뜀
    }
  }
  return out;
}

/** 페이지를 열어 대표 이미지 후보 찾기 */
export async function findPageImages(pageUrl: string): Promise<string[]> {
  const { res, url } = await safeFetch(pageUrl, "text/html,*/*");
  if (!res.ok) throw new Error(`페이지를 열지 못했어요 (${res.status})`);
  const html = (await readCapped(res, MAX_HTML_BYTES).catch(() => Buffer.alloc(0))).toString("utf8");
  return pageImageCandidates(html, url.toString());
}

/** 기본 버킷 (FIREBASE_CONFIG에 없으면 {프로젝트}.firebasestorage.app) */
function defaultBucket() {
  try {
    return getStorage().bucket();
  } catch {
    return getStorage().bucket(`${process.env.GCLOUD_PROJECT}.firebasestorage.app`);
  }
}

/** 줄여서(image-optimize) Storage에 올리고 누구나 볼 수 있는 다운로드 주소를 돌려줌 (토큰 방식, 앱·관리자 웹 모두 그대로 표시) */
export async function storeImage(original: Buffer, originalType: string, folder: string): Promise<string> {
  const { bytes, type } = await optimizeImage(original, originalType);
  const bucket = defaultBucket();
  const path = `event-images/${folder}/${randomUUID()}.${EXT[type]}`;
  const token = randomUUID();
  await bucket.file(path).save(bytes, {
    contentType: type,
    resumable: false,
    metadata: { cacheControl: "public, max-age=31536000", metadata: { firebaseStorageDownloadTokens: token } },
  });
  return `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encodeURIComponent(path)}?alt=media&token=${token}`;
}

/** 후보를 차례로 받아 처음 성공한 것을 저장 */
export async function storeFirstImage(candidates: string[], folder: string): Promise<{ imageUrl: string; from: string } | null> {
  for (const c of candidates.slice(0, 5)) {
    try {
      const { bytes, type } = await downloadImage(c);
      return { imageUrl: await storeImage(bytes, type, folder), from: c };
    } catch {
      // 다음 후보
    }
  }
  return null;
}
