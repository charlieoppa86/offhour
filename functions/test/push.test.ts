import assert from "node:assert/strict";
import { test } from "node:test";
import { isAdQuietHour, langTopic, pushText, sendPushSchema } from "../../shared/push-schema";
import { buildMessage, translatePush } from "../src/admin/push";

const base = { title: "성수 새 팝업", body: "이번 주말 열려요" };

test("sendPushSchema: 토픽은 all·region-* 만, 사용자는 UID 모양", () => {
  const ok = (data: unknown) => sendPushSchema.safeParse(data).success;
  assert.ok(ok({ ...base, target: { kind: "topic", topic: "all" } }));
  assert.ok(ok({ ...base, target: { kind: "topic", topic: "region-seongsu" } }));
  assert.ok(!ok({ ...base, target: { kind: "topic", topic: "region-busan" } }));
  assert.ok(ok({ ...base, target: { kind: "user", uid: "AbC123def456GHI" } }));
  assert.ok(!ok({ ...base, target: { kind: "user", uid: "../users" } }));
  assert.ok(!ok({ title: "", body: "x", target: { kind: "topic", topic: "all" } }));
});

test("sendPushSchema: 열 화면은 앱 안 주소만", () => {
  const link = (l: string) =>
    sendPushSchema.safeParse({ ...base, link: l, target: { kind: "topic", topic: "all" } }).success;
  assert.ok(link("/event/abc_12"));
  assert.ok(link("/my"));
  assert.ok(!link("https://example.com"));
  assert.ok(!link("/event/../settings"));
});

test("sendPushSchema: 링크 없음은 빠진 키·null 모두 받음 (Functions SDK가 undefined를 null로 보냄)", () => {
  const target = { kind: "topic", topic: "all" };
  const withNull = sendPushSchema.safeParse({ ...base, link: null, target });
  assert.ok(withNull.success);
  assert.equal(withNull.data.link, undefined);
  assert.ok(sendPushSchema.safeParse({ ...base, target }).success);
});

test("sendPushSchema: 광고는 지역 토픽에만 (공지·개별 발송 불가)", () => {
  const ad = (target: unknown) => sendPushSchema.safeParse({ ...base, ad: true, target }).success;
  assert.ok(ad({ kind: "topic", topic: "region-gangnam" }));
  assert.ok(!ad({ kind: "topic", topic: "all" }));
  assert.ok(!ad({ kind: "user", uid: "AbC123def456GHI" }));
});

test("광고 표시와 밤 시간 (서울 21시~8시)", () => {
  assert.deepEqual(pushText({ ...base, ad: true }).title, "(광고) 성수 새 팝업");
  assert.match(pushText({ ...base, ad: true }).body, /수신거부/);
  assert.deepEqual(pushText({ ...base, ad: false }), base);
  assert.equal(isAdQuietHour(new Date("2026-12-14T12:00:00Z")), true); // 21시
  assert.equal(isAdQuietHour(new Date("2026-12-14T22:59:00Z")), true); // 7:59
  assert.equal(isAdQuietHour(new Date("2026-12-14T23:00:00Z")), false); // 8시
  assert.equal(isAdQuietHour(new Date("2026-12-14T11:59:00Z")), false); // 20:59
});

test("buildMessage: 앱이 쓰는 data·채널·백그라운드 깨우기", () => {
  const input = sendPushSchema.parse({ ...base, link: "/event/e1", target: { kind: "topic", topic: "all" } });
  const m = buildMessage(input);
  assert.deepEqual(m.data, { kind: "notice", link: "/event/e1" });
  assert.equal(m.android?.notification?.channelId, "news");
  assert.equal(m.apns?.payload?.aps?.contentAvailable, true);
});

test("언어별 토픽·광고 표시 (다국어 3단계): 한국어는 예전 이름, 외국어는 접미사와 그 언어 표시", async () => {
  assert.equal(langTopic("all", "ko"), "all");
  assert.equal(langTopic("region-seongsu", "zh_Hant"), "region-seongsu-zh_Hant");
  const input = sendPushSchema.parse({ target: { kind: "topic", topic: "region-seongsu" }, title: "새 팝업", body: "성수에 열렸어요", ad: true });
  assert.equal(input.translate, true);
  assert.match(pushText(input, "en").title, /^\(Ad\) /);
  assert.match(pushText(input, "ja").body, /配信停止/);
  const translated = await translatePush(input, "en", async (texts) => texts.map((t) => `EN:${t}`));
  assert.equal(translated.title, "EN:새 팝업");
  assert.equal(buildMessage(translated, "en").notification?.title, "(Ad) EN:새 팝업");
  assert.equal(await translatePush(input, "ko", async () => ["x", "y"]), input);
});
