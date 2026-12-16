import sharp from "sharp";

/**
 * 대표 이미지 줄이기 (ADM-09). 원본(최대 5MB, 2560px PNG 등)을 그대로 두면 앱이 작은 썸네일을 그릴 때도
 * 원본 전체를 내려받아 해석해야 해서 목록이 무거워집니다. 저장 전에 크기와 형식을 맞춥니다.
 *
 * - 가로 1080px(상세 화면 전체 너비), 세로 2160px 안으로 줄임. 더 작으면 키우지 않음
 * - 투명한 부분이 없으면 JPEG(품질 82), 있으면 색 수를 줄인 PNG (로고 등). 공유 미리보기(og:image)에서도 잘 보이는 형식
 * - 사진 방향(EXIF)은 픽셀에 반영하고 메타데이터는 지움
 * - 줄인 결과가 원본보다 크고 원본이 이미 작으면 원본을 그대로 씀. 해석하지 못하는 파일도 원본 그대로
 */
export const MAX_WIDTH = 1080;
export const MAX_HEIGHT = 2160;
const JPEG_QUALITY = 82;

export async function optimizeImage(bytes: Buffer, type: string): Promise<{ bytes: Buffer; type: string }> {
  let meta: sharp.Metadata;
  try {
    meta = await sharp(bytes, { failOn: "none" }).metadata();
  } catch {
    return { bytes, type };
  }
  const base = () => sharp(bytes, { failOn: "none" }).rotate().resize({
    width: MAX_WIDTH,
    height: MAX_HEIGHT,
    fit: "inside",
    withoutEnlargement: true,
  });

  let opaque = true;
  if (meta.hasAlpha) {
    const stats = await sharp(bytes, { failOn: "none" }).stats();
    opaque = stats.isOpaque;
  }
  const out = opaque
    ? { bytes: await base().flatten({ background: "#ffffff" }).jpeg({ quality: JPEG_QUALITY, mozjpeg: true }).toBuffer(), type: "image/jpeg" }
    : { bytes: await base().png({ palette: true, quality: 90, compressionLevel: 9 }).toBuffer(), type: "image/png" };

  const small = (meta.width ?? 0) <= MAX_WIDTH && (meta.height ?? 0) <= MAX_HEIGHT && (meta.orientation ?? 1) === 1;
  if (small && out.bytes.length >= bytes.length && type !== "image/gif") return { bytes, type };
  return out;
}
