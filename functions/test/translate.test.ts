import assert from "node:assert/strict";
import { test } from "node:test";
import { applyI18nEdits } from "../src/admin/events";
import { i18nTitles, translateEvent, translateMany, type Translator } from "../src/lib/translate";

/** 가짜 번역: "[언어] 원문" (호출 기록) */
function fake(): Translator & { calls: { texts: string[]; target: string }[] } {
  const calls: { texts: string[]; target: string }[] = [];
  const t = (async (texts: string[], target: string) => {
    calls.push({ texts, target });
    return texts.map((x) => `[${target}] ${x}`);
  }) as Translator & { calls: typeof calls };
  t.calls = calls;
  return t;
}

test("translateEvent: 네 언어로 제목·운영 시간, 운영 시간이 없으면 제목만", async () => {
  const t = fake();
  const out = await translateEvent({ title: "치이카와 팝업", openingHours: "10:00~20:00" }, t);
  assert.deepEqual(out.en, { title: "[en] 치이카와 팝업", openingHours: "[en] 10:00~20:00" });
  assert.equal(out.zh_Hant?.title, "[zh_Hant] 치이카와 팝업");
  assert.equal(t.calls.length, 4);
  const noHours = await translateEvent({ title: "전시" }, fake());
  assert.deepEqual(noHours.ja, { title: "[ja] 전시" });
});

test("translateEvent: 관리자가 고친 언어는 번역하지 않고 그대로", async () => {
  const t = fake();
  const out = await translateEvent(
    { title: "치이카와 팝업" },
    t,
    { en: { title: "Chiikawa Pop-up" } },
    { en: true },
  );
  assert.deepEqual(out.en, { title: "Chiikawa Pop-up" });
  assert.deepEqual(t.calls.map((c) => c.target), ["ja", "zh", "zh_Hant"]);
});

test("translateMany: 언어마다 한 번에 묶어 번역, 운영 시간 유무가 섞여도 순서대로", async () => {
  const t = fake();
  const out = await translateMany(
    [
      { id: "a", src: { title: "가", openingHours: "10시" } },
      { id: "b", src: { title: "나" } },
      { id: "c", src: { title: "다" }, existing: { ja: { title: "ダ" } }, manual: { ja: true } },
    ],
    t,
  );
  assert.equal(t.calls.length, 4);
  assert.deepEqual(t.calls[0].texts, ["가", "10시", "나", "다"]);
  assert.deepEqual(out.get("a")?.en, { title: "[en] 가", openingHours: "[en] 10시" });
  assert.deepEqual(out.get("b")?.en, { title: "[en] 나" });
  assert.deepEqual(out.get("c")?.ja, { title: "ダ" });
  assert.deepEqual(t.calls[1].texts, ["가", "10시", "나"]); // ja: c는 직접 고침이라 빠짐
});

test("i18nTitles: 제목만 모음", () => {
  assert.deepEqual(i18nTitles({ en: { title: "A", openingHours: "x" }, ja: { title: "B" } }), { en: "A", ja: "B" });
  assert.deepEqual(i18nTitles(undefined), {});
});

test("applyI18nEdits: 보낸 언어는 직접 고침, 제목을 비우면 직접 고침을 풀어 다시 자동 번역", () => {
  const r = applyI18nEdits(
    { en: { title: "Chikawa" }, ja: { title: "ちいかわ" } },
    { ja: true },
    { en: { title: "Chiikawa Pop-up", openingHours: "10–20" }, ja: { title: "" } },
  );
  assert.deepEqual(r.i18n.en, { title: "Chiikawa Pop-up", openingHours: "10–20" });
  assert.deepEqual(r.i18nManual, { en: true });
  assert.deepEqual(applyI18nEdits(undefined, undefined, undefined), { i18n: {}, i18nManual: {} });
});
