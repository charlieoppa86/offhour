// 이미 올라간 대표 이미지(event-images/)를 서버 저장 때와 같은 방식(functions/src/lib/image-optimize.ts)으로 줄입니다.
// 같은 경로·같은 다운로드 토큰으로 덮어써서 행사·후보 문서의 imageUrl은 그대로 둡니다 (형식만 바뀔 수 있음).
// 원본은 먼저 백업하세요: gcloud storage cp -r gs://offhour-2026.firebasestorage.app/event-images gs://offhour-2026.firebasestorage.app/backup/event-images-YYYYMMDD
// 준비: gcloud auth application-default login, cd functions && npm run build
// 사용: node optimize-event-images.mjs          (바뀔 크기만 보여 줌)
//       node optimize-event-images.mjs --apply  (덮어쓰기)
import { applicationDefault, initializeApp } from "firebase-admin/app";
import { getStorage } from "firebase-admin/storage";
import { optimizeImage } from "../functions/lib/functions/src/lib/image-optimize.js";

const PROJECT_ID = "offhour-2026";
const apply = process.argv.includes("--apply");
initializeApp({ credential: applicationDefault(), projectId: PROJECT_ID, storageBucket: `${PROJECT_ID}.firebasestorage.app` });
const bucket = getStorage().bucket();

const [files] = await bucket.getFiles({ prefix: "event-images/" });
let before = 0;
let after = 0;
for (const file of files) {
  const [bytes] = await file.download();
  const type = file.metadata.contentType ?? "application/octet-stream";
  const out = await optimizeImage(bytes, type);
  before += bytes.length;
  after += out.bytes.length;
  const changed = out.bytes !== bytes;
  console.log(`${changed ? "줄임" : "그대로"} ${file.name} ${type} ${bytes.length} → ${out.type} ${out.bytes.length}`);
  if (!apply || !changed) continue;
  await file.save(out.bytes, {
    contentType: out.type,
    resumable: false,
    metadata: {
      cacheControl: file.metadata.cacheControl ?? "public, max-age=31536000",
      metadata: file.metadata.metadata, // firebaseStorageDownloadTokens 유지
    },
  });
}
console.log(`${files.length}개 ${before} → ${after} bytes ${apply ? "(덮어씀)" : "(미리보기, --apply로 적용)"}`);
