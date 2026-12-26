// 이미 있는 행사에 관심 분류(genres) 한 번 매기기 (앱 홈 칩, 2026-12-26).
// 분류가 저장된 적 없는 행사(genres 칸 없음)만, 제목·주소 단어 규칙(shared/event-genres.ts)으로 매깁니다.
// 운영자가 관리자 웹에서 고른 분류는 건드리지 않습니다. 매긴 뒤 공개 행사가 걸친 달의 월 묶음을 다시 만듭니다.
// 함수 코드(functions/lib)를 그대로 쓰므로 먼저 빌드합니다.
// 준비: gcloud auth application-default login, (cd functions && npm run build)
// 사용: node scripts/genre-backfill.mjs          (몇 건·어떻게 매길지만)
//       node scripts/genre-backfill.mjs --apply  (저장 + 월 묶음 다시 만들기)
import { createRequire } from "node:module";

const require = createRequire(new URL("../functions/package.json", import.meta.url));
const { applicationDefault, initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { eventGenres } = require("./lib/shared/event-genres.js");
const { rebuildCalendars } = require("./lib/functions/src/lib/calendars.js");

const apply = process.argv.includes("--apply");
initializeApp({ credential: applicationDefault(), projectId: "offhour-2026" });
const db = getFirestore();

const snap = await db.collection("events").get();
const todo = snap.docs.filter((d) => !Array.isArray(d.get("genres")) && d.get("status") !== "deleted");
const counts = {};
const plan = todo.map((d) => {
  const genres = eventGenres(d.get("category"), d.get("title") ?? "", d.get("address") ?? "");
  const key = `${d.get("category")}:${genres.join("+") || "(없음)"}`;
  counts[key] = (counts[key] ?? 0) + 1;
  return { d, genres };
});
console.log(`분류 없는 행사 ${todo.length}건 (전체 ${snap.size}건)`);
for (const [k, n] of Object.entries(counts).sort()) console.log(`  ${k} ${n}`);
if (!apply) process.exit(0);

const writer = db.bulkWriter();
const months = new Set();
for (const { d, genres } of plan) {
  writer.update(d.ref, { genres });
  if (d.get("status") === "published") for (const m of d.get("months") ?? []) months.add(m);
}
await writer.close();
await rebuildCalendars(months);
console.log(`${plan.length}건 저장, 월 묶음 ${months.size}개 다시 만듦`);
