import assert from "node:assert/strict";
import { test } from "node:test";
import sharp from "sharp";
import { MAX_WIDTH, optimizeImage } from "../src/lib/image-optimize";

/** 무늬가 있어 잘 압축되지 않는 이미지 (사진 대신) */
async function noisy(width: number, height: number, channels: 3 | 4, alpha = 255) {
  const raw = Buffer.alloc(width * height * channels);
  for (let i = 0; i < raw.length; i++) raw[i] = (i * 2654435761) >>> 24;
  if (channels === 4) for (let i = 3; i < raw.length; i += 4) raw[i] = alpha;
  return sharp(raw, { raw: { width, height, channels } });
}

test("optimizeImage: 큰 불투명 PNG → 가로 1080 JPEG, 더 작게", async () => {
  const png = await (await noisy(2560, 2560, 3)).png().toBuffer();
  const out = await optimizeImage(png, "image/png");
  assert.equal(out.type, "image/jpeg");
  const meta = await sharp(out.bytes).metadata();
  assert.equal(meta.width, MAX_WIDTH);
  assert.equal(meta.height, MAX_WIDTH);
  assert.ok(out.bytes.length < png.length);
});

test("optimizeImage: 세로로 긴 포스터는 가로 1080 유지, 세로 2160 이하", async () => {
  const jpg = await (await noisy(1500, 4000, 3)).jpeg().toBuffer();
  const meta = await sharp((await optimizeImage(jpg, "image/jpeg")).bytes).metadata();
  assert.ok(meta.width! <= MAX_WIDTH && meta.height! <= 2160);
  assert.equal(meta.height, 2160);
});

test("optimizeImage: 투명한 부분이 있으면 PNG 유지 (로고)", async () => {
  const png = await (await noisy(1600, 800, 4, 0)).png().toBuffer();
  const out = await optimizeImage(png, "image/png");
  assert.equal(out.type, "image/png");
  const meta = await sharp(out.bytes).metadata();
  assert.equal(meta.width, MAX_WIDTH);
  assert.ok(meta.hasAlpha);
});

test("optimizeImage: 이미 작은 JPEG은 원본 그대로, 해석 못 하는 파일도 그대로", async () => {
  const small = await (await noisy(300, 300, 3)).jpeg({ quality: 60 }).toBuffer();
  const out = await optimizeImage(small, "image/jpeg");
  assert.ok(out.bytes.length <= small.length);
  const junk = Buffer.from("not an image");
  assert.deepEqual(await optimizeImage(junk, "image/png"), { bytes: junk, type: "image/png" });
});
