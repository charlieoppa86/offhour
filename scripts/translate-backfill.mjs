// 기존 행사에 "번역 필요" 표시 (다국어 2단계, 2026-12-18).
// 공개 중이고 아직 안 끝난 행사 중 번역(i18n)이 없는 것에 needsTranslation=true를 달면,
// 매시간 15분 예약 작업 translateEvents(FN-06)가 번역합니다 (한 번에 300건, 남으면 다음 시간).
// 바로 돌리려면: gcloud scheduler jobs run firebase-schedule-translateEvents-asia-northeast3 --location asia-northeast3
// 준비: gcloud auth application-default login
// 사용: node translate-backfill.mjs          (몇 건인지만)
//       node translate-backfill.mjs --apply  (표시)
import { applicationDefault, initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";

const PROJECT_ID = "offhour-2026";
const apply = process.argv.includes("--apply");
initializeApp({ credential: applicationDefault(), projectId: PROJECT_ID });
const db = getFirestore();

const today = new Date(Date.now() + 9 * 3600_000).toISOString().slice(0, 10); // 서울 날짜
// 색인을 따로 만들지 않게 끝나는 날로만 읽고 공개 여부는 여기서 거름
const snap = await db.collection("events").where("endDate", ">=", today).get();
const published = snap.docs.filter((d) => d.get("status") === "published");
const todo = published.filter((d) => !d.get("i18n"));
let chars = 0;
for (const d of todo) chars += (d.get("title")?.length ?? 0) + (d.get("openingHours")?.length ?? 0);
console.log(`공개 중 ${published.length}건 중 번역 없음 ${todo.length}건, 원문 ${chars}자 × 4개 언어 = 약 ${chars * 4}자`);
if (!apply) process.exit(0);
const writer = db.bulkWriter();
for (const d of todo) writer.update(d.ref, { needsTranslation: true });
await writer.close();
console.log(`${todo.length}건 표시함`);
