// 처리 전 팝업 후보 묶음을 새 규칙(shared/popup-match.ts)으로 한 번 다시 묶기 (2026-12-30).
// 처리 전(new) 묶음의 글만 옮깁니다. 이미 처리한 팝업과 같은 글은 그 묶음에 붙어 목록에서 빠집니다.
// 비게 된 처리 전 묶음 문서는 지웁니다. 적용하기 전에 바뀌는 문서를 backup/ 에 저장합니다.
// 준비: gcloud auth application-default login, (cd functions && npm run build)
// 사용: node scripts/popup-regroup.mjs [미리보기.md]   (미리보기만)
//       node scripts/popup-regroup.mjs --apply         (백업 + 적용)
import { mkdirSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";

const require = createRequire(new URL("../functions/package.json", import.meta.url));
const { applicationDefault, initializeApp } = require("firebase-admin/app");
const { FieldValue, getFirestore } = require("firebase-admin/firestore");
const { assignGroups, addTokens, groupTokens, pickTitle } = require("./lib/functions/src/jobs/popup-groups.js");
const { GROUP_OPEN_DAYS, groupsToMatch, sinceDate, summarize } = require("./lib/functions/src/jobs/collect-popup-candidates.js");
const { seoulToday } = require("./lib/functions/src/jobs/seoul-events.js");
const { popupCategory } = require("./lib/shared/candidate-categories.js");
const { isRoundup } = require("./lib/shared/popup-match.js");

// 삭제한 묶음이 있어도 목록에 한 줄로 남길 팝업 (운영자 결정 2026-12-30: 등록된 행사가 없음)
const KEEP = [
  { name: "슈가슈가룬", region: "hongdae", re: /슈가슈가룬/ },
  { name: "가나디 우체국", region: "yeouido", re: /가나디/ },
  { name: "텔레토비", region: "yeouido", re: /텔레토비/ },
  { name: "숲소리 아기침대", region: "gangnam", re: /숲소리/ },
  { name: "콩제슬래드", region: "gangnam", re: /콩제슬래드/ },
  { name: "바이오던스 해리포터", region: "seongsu", re: /바이오던스/ },
  { name: "올리브영N 해리포터", region: "seongsu", re: /^(?!.*호그와트)(?=.*올리브영).*해리포터/ },
];
// 여러 팝업을 나열했지만 모음글로 알아보지 못하는 제목: 혼자 둠
const ALONE = [/베통 응커피 숲소리/];

const apply = process.argv.includes("--apply");
initializeApp({ credential: applicationDefault(), projectId: "offhour-2026" });
const db = getFirestore();
const today = seoulToday();

const [newSnap, recent, deleted, postSnap] = await Promise.all([
  db.collection("popupGroups").where("status", "==", "new").get(),
  db.collection("popupGroups").where("lastPostedAt", ">=", sinceDate(today, GROUP_OPEN_DAYS)).get(),
  db.collection("popupGroups").where("status", "==", "deleted").get(),
  db.collection("popupCandidates").where("status", "==", "new").get(),
]);
const groups = new Map(newSnap.docs.map((d) => [d.id, d]));
const handled = groupsToMatch(recent.docs, deleted.docs).filter((d) => d.get("status") !== "new");
const handledById = new Map(handled.map((d) => [d.id, d]));
const postDocs = new Map(postSnap.docs.filter((d) => groups.has(d.get("groupId"))).map((d) => [d.id, d]));
const posts = [...postDocs.values()].map((d) => ({ id: d.id, ...d.data() }));

const kept = KEEP.map(() => []);
const alone = [];
const rest = [];
for (const p of posts) {
  if (ALONE.some((re) => re.test(p.title))) alone.push(p);
  else {
    const i = isRoundup(p.title) ? -1 : KEEP.findIndex((k) => k.region === p.region && k.re.test(p.title));
    (i >= 0 ? kept[i] : rest).push(p);
  }
}
const { joins, created } = assignGroups(
  rest,
  handled.map((d) => ({
    id: d.id,
    region: d.get("region"),
    title: d.get("title"),
    tokens: d.get("tokens") ?? [],
    votes: d.get("votes"),
    decided: d.get("status") !== "expired",
  })),
);
const clusters = [...kept.filter((l) => l.length > 0), ...alone.map((p) => [p]), ...created.map((c) => c.members)];

// 묶음마다 이어 쓸 문서: 그 묶음에 글이 가장 많은 기존 문서 (한 문서는 한 번만)
const from = (list) => {
  const n = new Map();
  for (const p of list) n.set(p.groupId, (n.get(p.groupId) ?? 0) + 1);
  return [...n].sort((a, b) => b[1] - a[1]);
};
const used = new Set();
const plan = clusters
  .sort((a, b) => b.length - a.length)
  .map((members) => {
    const id = from(members).map(([g]) => g).find((g) => !used.has(g)) ?? null;
    if (id) used.add(id);
    return { id, members };
  });
const emptied = [...groups.keys()].filter((id) => !used.has(id) && posts.some((p) => p.groupId === id));

const joined = [...joins].map(([id, list]) => ({ g: handledById.get(id), list }));
const nJoined = joined.reduce((n, j) => n + j.list.length, 0);
console.log(`처리 전 ${groups.size}줄(글 ${posts.length}개) → ${groups.size - emptied.length + plan.filter((x) => !x.id).length}줄`);
console.log(`  이미 처리한 묶음에 붙는 글 ${nJoined}개 (묶음 ${joined.length}개), 비어서 지우는 묶음 문서 ${emptied.length}개, 새 묶음 ${plan.filter((x) => !x.id).length}개`);
KEEP.forEach((k, i) => console.log(`  남김: ${k.name} ${from(kept[i]).length}줄 → ${kept[i].length ? 1 : 0}줄 (글 ${kept[i].length}개)`));

const out = process.argv.slice(2).find((a) => !a.startsWith("--"));
if (out) {
  const lines = ["# 한 줄로 합쳐짐"];
  for (const { members } of plan) {
    if (from(members).length < 2) continue;
    lines.push("", `## ${members[0].region} · ${pickTitle(members)} (${from(members).length}줄 → 1줄)`, ...members.map((m) => `- ${m.title}`));
  }
  lines.push("", "# 이미 처리한 묶음에 붙어 목록에서 빠짐");
  for (const { g, list } of joined) lines.push("", `## [${g.get("status")}] ${g.get("region")} · ${g.get("title")}`, ...list.map((m) => `- ${m.title}`));
  writeFileSync(out, lines.join("\n") + "\n");
}
if (!apply) process.exit(0);

const dir = new URL("../backup/", import.meta.url);
mkdirSync(dir, { recursive: true });
const file = new URL(`popup-regroup-${new Date().toISOString().replace(/[:.]/g, "-")}.json`, dir);
const dump = (docs) => docs.map((d) => ({ path: d.ref.path, data: d.data() }));
writeFileSync(file, JSON.stringify({ groups: dump([...groups.values(), ...joined.map((j) => j.g)]), posts: dump([...postDocs.values()]) }));
console.log(`백업: ${file.pathname}`);

const now = FieldValue.serverTimestamp();
const writer = db.bulkWriter();
const failed = [];
const track = (p) => p.catch((err) => failed.push(String(err)));
for (const { id, members } of plan) {
  const tokens = groupTokens(members);
  const title = pickTitle(members);
  const data = { title, tokens, ...summarize(null, members, today), updatedAt: now };
  const ref = id ? groups.get(id).ref : db.collection("popupGroups").doc();
  if (id) track(writer.update(ref, data));
  else {
    const { genre, hints: genreHints } = popupCategory(title, tokens);
    track(writer.create(ref, { region: members[0].region, genre, genreHints, ...data, status: "new", createdAt: now }));
  }
  for (const m of members) if (m.groupId !== ref.id) track(writer.update(postDocs.get(m.id).ref, { groupId: ref.id }));
}
for (const { g, list } of joined) {
  const status = g.get("status");
  const eventId = g.get("eventId");
  track(writer.update(g.ref, { ...summarize(g.data(), list, today), tokens: addTokens(g.get("tokens") ?? [], g.get("title") ?? "", list), updatedAt: now }));
  for (const m of list) track(writer.update(postDocs.get(m.id).ref, { groupId: g.id, status, reviewedAt: now, ...(eventId ? { eventId } : {}) }));
}
await writer.flush();
// 글을 모두 옮긴 뒤에만 빈 묶음을 지움
if (failed.length === 0) for (const id of emptied) track(writer.delete(groups.get(id).ref));
await writer.close();
if (failed.length > 0) {
  console.error(`실패 ${failed.length}건 (빈 묶음은 지우지 않음):`, failed.slice(0, 5));
  process.exit(1);
}
console.log("적용 완료");
