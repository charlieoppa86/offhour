import { FieldValue, GeoPoint, getFirestore, type DocumentData } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { defineSecret } from "firebase-functions/params";
import { onSchedule } from "firebase-functions/scheduler";
import { startRun } from "../lib/job-run";
import { AREA_RULES, regionFromArea, regionFromGuOnly, type Area } from "../../../shared/region-areas";
import { rebuildCalendars } from "../lib/calendars";
import { monthsBetween, searchTokens } from "../lib/event-fields";
import { i18nTitles } from "../lib/translate";
import { addressFromPoint, areaFromPoint } from "../lib/kakao";
import { eventGenres } from "../../../shared/event-genres";
import { fetchCultureDetail, fetchCultureExhibitions, toCultureExhibition, withDetail, type CultureDetail } from "./culture-events";
import { isSameEvent, type EventKey } from "./dedupe";
import {
  displayAddress,
  fallbackAddress,
  fetchSeoulExhibitions,
  seoulToday,
  toExhibition,
  type Exhibition,
  type Source,
} from "./seoul-events";

/**
 * FN-01 전시 자동 수집 (api.md 5-1). 매일 05:00 (서울).
 *
 * 서울시 문화행사(EXT-01) 전시/미술 + 한눈에보는문화정보(EXT-02) 서울 전시 → 지난 행사 제외
 * → 출처끼리·기존 행사와 같은 전시는 하나만 (서울시 먼저) → 지역 판정(11개 밖은 저장 안 함)
 * → events/{source}_{sourceId}에 새로 만들기·갱신 → 바뀐 달의 월 묶음을 한 번에 다시 만듦.
 * 한 출처가 실패해도 다른 출처는 처리합니다 (둘 다 실패하면 실패).
 *
 * 지켜야 할 것
 * - 운영자가 숨김·삭제한 행사는 다시 공개하지 않음 (status는 처음 만들 때만 정함)
 * - 운영자가 관리자 웹에서 고친 행사(updatedBy가 이 작업이 아님)는 덮어쓰지 않음
 * - 좌표가 그대로면 카카오를 다시 부르지 않음 (지역·주소 재사용)
 */

const SEOUL_OPENAPI_KEY = defineSecret("SEOUL_OPENAPI_KEY");
const KAKAO_REST_KEY = defineSecret("KAKAO_REST_KEY");
const DATA_GO_KR_KEY = defineSecret("DATA_GO_KR_KEY");

export const JOB = "job:collect-exhibitions";
const SOURCE_NAME: Record<Source, string> = { seoul_api: "서울문화포털", culture_api: "문화포털" };

export type Kakao = {
  area(point: { lat: number; lng: number }): Promise<Area | null>;
  address(point: { lat: number; lng: number }): Promise<string | null>;
};

type Place =
  | { status: "ok"; region: string; address: string; kakaoCalls: number }
  | { status: "outside" | "unresolved"; kakaoCalls: number };

const samePoint = (geo: unknown, p?: { lat: number; lng: number }) =>
  geo instanceof GeoPoint && !!p && Math.abs(geo.latitude - p.lat) < 1e-6 && Math.abs(geo.longitude - p.lng) < 1e-6;

/**
 * 지역·주소 정하기.
 * ① 11개 지역 규칙이 없는 구(노원구 등)는 바로 밖 ② 좌표가 예전과 같으면 저장된 값 재사용
 * ③ 카카오로 법정·행정동 → 지역, 도로명 주소 ④ 카카오를 못 쓰면 구만으로 정해지는 지역(용산·송파·종로)만
 */
export async function resolvePlace(ex: Exhibition, existing: DocumentData | undefined, kakao: Kakao | null): Promise<Place> {
  if (!AREA_RULES.some((r) => r.gu === ex.gu)) return { status: "outside", kakaoCalls: 0 };

  if (existing?.region && existing.address && samePoint(existing.geo, ex.point)) {
    return { status: "ok", region: existing.region, address: existing.address, kakaoCalls: 0 };
  }

  let calls = 0;
  if (kakao && ex.point) {
    try {
      calls++;
      const area = await kakao.area(ex.point);
      if (area) {
        const region = regionFromArea(area);
        if (!region) return { status: "outside", kakaoCalls: calls };
        calls++;
        const road = await kakao.address(ex.point).catch(() => null);
        return {
          status: "ok",
          region,
          address: road ? displayAddress(road, ex.place) : fallbackAddress(ex),
          kakaoCalls: calls,
        };
      }
    } catch (err) {
      logger.warn("카카오 좌표 → 행정구역 실패, 구만으로 판정", { sourceId: ex.sourceId, err: String(err) });
    }
  }

  const region = regionFromGuOnly("서울", ex.gu);
  return region
    ? { status: "ok", region, address: fallbackAddress(ex), kakaoCalls: calls }
    : { status: "unresolved", kakaoCalls: calls };
}

/** 저장할 필드 (createdAt·status 제외). 없는 선택 필드는 null → 갱신 때 지웁니다. */
/// translatedTitles: 제목이 그대로인 기존 행사의 번역 제목. 검색어에 함께 넣어야 번역 검색어가 지워지지 않고,
/// 매번 "바뀜"으로 보지 않습니다 (2026-12-26 다국어 검토에서 발견: 매일 덮어써 번역 검색어가 빠져 있었음).
export function eventFields(
  ex: Exhibition,
  place: { region: string; address: string },
  translatedTitles: string[] = [],
) {
  return {
    title: ex.title,
    brand: ex.brand ?? null,
    category: "exhibition",
    region: place.region,
    startDate: ex.startDate,
    endDate: ex.endDate,
    months: monthsBetween(ex.startDate, ex.endDate),
    openingHours: ex.openingHours ?? null,
    admission: ex.admission ?? null,
    address: place.address,
    geo: ex.point ? new GeoPoint(ex.point.lat, ex.point.lng) : null,
    imageUrl: ex.imageUrl ?? null,
    officialUrl: ex.officialUrl ?? null,
    sourceName: SOURCE_NAME[ex.source],
    source: ex.source,
    sourceId: ex.sourceId,
    searchTokens: searchTokens(ex.title, ex.brand, ...translatedTitles),
    // 관심 분류 (2026-12-26): 제목, 없으면 장소 이름·주소로. 운영자가 고친 행사는 위에서 건너뛰므로 덮어쓰지 않음
    genres: eventGenres("exhibition", ex.title, `${ex.place} ${place.address}`),
  };
}

type Fields = ReturnType<typeof eventFields>;

/** 예전 문서와 비교해 바뀐 게 있는지 (geo는 좌표 값으로 비교) */
export function hasChanges(next: Fields, old: DocumentData): boolean {
  return (Object.keys(next) as (keyof Fields)[]).some((k) => {
    const a = next[k];
    const b = old[k] ?? null;
    if (a instanceof GeoPoint || b instanceof GeoPoint) {
      return !(a instanceof GeoPoint && b instanceof GeoPoint && a.isEqual(b));
    }
    return JSON.stringify(a) !== JSON.stringify(b);
  });
}

/** null인 선택 필드: 새 문서에서는 빼고, 갱신에서는 지움 */
function forWrite(fields: Fields, isUpdate: boolean) {
  return Object.fromEntries(
    Object.entries(fields)
      .filter(([, v]) => v !== null || isUpdate)
      .map(([k, v]) => [k, v === null ? FieldValue.delete() : v]),
  );
}

export type CollectResult = {
  /** 출처별 받은 건수, 실패하면 오류 문구 */
  sources: Partial<Record<Source, number | string>>;
  created: number;
  updated: number;
  unchanged: number;
  skipped: Record<string, number>;
  kakaoCalls: number;
  detailCalls: number;
  months: string[];
};

export type CultureClient = {
  list(): Promise<Record<string, string>[]>;
  detail(seq: string): Promise<CultureDetail | null>;
};

/** fetch 실패는 "fetch failed"만 보여서 원인(연결 시간 초과·DNS 등)을 덧붙입니다 */
export function errText(err: unknown): string {
  const cause = (err as { cause?: { code?: string; message?: string } })?.cause;
  return cause ? `${String(err)} (${cause.code ?? cause.message ?? String(cause)})` : String(err);
}

const docId = (ex: Pick<Exhibition, "source" | "sourceId">) => `${ex.source}_${ex.sourceId}`;

/** 저장된 주소 "서울 마포구 …"에서 구 */
const guFromAddress = (address: unknown) =>
  typeof address === "string" ? (address.match(/^서울(?:특별시)?\s+(\S+[구군])/)?.[1] ?? "") : "";

/** 같은 전시가 이미 있는지 볼 기존 행사: 아직 안 끝난 것 전부 (수동 등록 포함) */
async function existingKeys(today: string): Promise<(EventKey & { id: string })[]> {
  const snap = await getFirestore().collection("events").where("endDate", ">=", today).select("title", "address").get();
  return snap.docs.map((d) => ({ id: d.id, title: String(d.get("title") ?? ""), gu: guFromAddress(d.get("address")) }));
}

/**
 * 같은 전시는 하나만. 순서가 우선순위(서울시 → 문화정보).
 * 자기 문서가 이미 있으면 그대로 두고, 다른 문서(다른 출처·수동 등록)나 이번에 먼저 고른 것과 같으면 건너뜁니다.
 */
export function pickUnique(
  list: Exhibition[],
  existing: (EventKey & { id: string })[],
): { picked: Exhibition[]; duplicates: number } {
  const own = new Set(existing.map((e) => e.id));
  const picked: Exhibition[] = [];
  let duplicates = 0;
  for (const ex of list) {
    const id = docId(ex);
    const dup =
      !own.has(id) && (existing.some((e) => e.id !== id && isSameEvent(e, ex)) || picked.some((p) => isSameEvent(p, ex)));
    if (dup) duplicates++;
    else picked.push(ex);
  }
  return { picked, duplicates };
}

/**
 * 문화정보 상세를 다시 받을지: 새 행사, 좌표가 바뀐 경우, 예전에 상세를 못 받아 공식 링크가 없는 경우
 * (구를 모르면 상세 주소로 알아냄)
 */
export function needsDetail(ex: Exhibition, old: DocumentData | undefined): boolean {
  if (ex.source !== "culture_api") return false;
  if (ex.gu && !AREA_RULES.some((r) => r.gu === ex.gu)) return false; // 11개 지역 밖 구는 상세 불필요
  return !old || !samePoint(old.geo, ex.point) || !old.officialUrl;
}

/** 상세를 안 받을 때는 예전에 상세로 저장한 링크·포스터를 유지 (매일 바뀐 것으로 보이지 않게) */
function keepDetail(ex: Exhibition, old: DocumentData | undefined): Exhibition {
  if (ex.source !== "culture_api" || !old) return ex;
  return { ...ex, officialUrl: old.officialUrl ?? ex.officialUrl, imageUrl: old.imageUrl ?? ex.imageUrl };
}

export async function collectExhibitionsOnce(opts: {
  seoulKey: string;
  culture: CultureClient | null;
  kakao: Kakao | null;
  today?: string;
  fetchRows?: typeof fetchSeoulExhibitions;
}): Promise<CollectResult> {
  const today = opts.today ?? seoulToday();
  const result: CollectResult = { sources: {}, created: 0, updated: 0, unchanged: 0, skipped: {}, kakaoCalls: 0, detailCalls: 0, months: [] };
  const skip = (reason: string, n = 1) => (result.skipped[reason] = (result.skipped[reason] ?? 0) + n);

  // ① 출처별로 받기 (한쪽이 실패해도 계속)
  const list: Exhibition[] = [];
  const seen = new Set<string>();
  const add = (ex: Exhibition | string) => {
    if (typeof ex === "string") return skip(ex);
    if (seen.has(docId(ex))) return skip("duplicate"); // 같은 출처에서 두 번 오면 앞의 것(최근 등록)만
    seen.add(docId(ex));
    list.push(ex);
  };

  const [seoul, culture] = await Promise.allSettled([
    (opts.fetchRows ?? fetchSeoulExhibitions)(opts.seoulKey),
    opts.culture ? opts.culture.list() : Promise.resolve(null),
  ]);
  if (seoul.status === "fulfilled") {
    result.sources.seoul_api = seoul.value.length;
    for (const row of seoul.value) add(toExhibition(row, today));
  } else {
    result.sources.seoul_api = errText(seoul.reason);
    logger.error("서울시 문화행사 받기 실패", { err: errText(seoul.reason) });
  }
  if (culture.status === "fulfilled" && culture.value) {
    result.sources.culture_api = culture.value.length;
    for (const item of culture.value) add(toCultureExhibition(item, today));
  } else if (culture.status === "rejected") {
    result.sources.culture_api = errText(culture.reason);
    logger.error("문화정보 받기 실패", { err: errText(culture.reason) });
  }
  const failed = Object.values(result.sources).filter((v) => typeof v === "string");
  if (failed.length > 0 && failed.length === Object.keys(result.sources).length) {
    throw new Error(`모든 출처 실패: ${failed.join(" / ")}`);
  }
  if (list.length === 0) return result;

  // ② 같은 전시는 하나만
  const { picked, duplicates } = pickUnique(list, await existingKeys(today));
  if (duplicates) skip("duplicate", duplicates);
  if (picked.length === 0) return result;

  const db = getFirestore();
  const snaps = await db.getAll(...picked.map((ex) => db.doc(`events/${docId(ex)}`)));
  const byId = new Map(picked.map((ex) => [docId(ex), ex]));
  const months = new Set<string>();
  const writer = db.bulkWriter();

  for (const snap of snaps) {
    const old = snap.exists ? snap.data() : undefined;
    let ex = byId.get(snap.id)!;

    if (old && old.updatedBy !== JOB) {
      skip("edited-by-admin");
      continue;
    }

    if (opts.culture && needsDetail(ex, old)) {
      result.detailCalls++;
      const detail = await opts.culture.detail(ex.sourceId).catch((err) => {
        logger.warn("문화정보 상세 실패", { sourceId: ex.sourceId, err: String(err) });
        return null;
      });
      ex = withDetail(ex, detail);
    } else {
      ex = keepDetail(ex, old);
    }

    const place = await resolvePlace(ex, old, opts.kakao);
    result.kakaoCalls += place.kakaoCalls;
    if (place.status !== "ok") {
      skip(place.status); // outside: 11개 지역 밖 / unresolved: 동을 몰라 판정 못 함 (다음 실행에 재시도)
      continue;
    }

    const fields = eventFields(
      ex,
      place,
      old && old.title === ex.title ? Object.values(i18nTitles(old.i18n)) : [],
    );
    if (old) {
      if (!hasChanges(fields, old)) {
        result.unchanged++;
        continue;
      }
      // 제목·운영 시간이 바뀌면 다시 번역 (FN-06)
      const retranslate = old.title !== fields.title || (old.openingHours ?? null) !== fields.openingHours;
      writer.update(snap.ref, {
        ...forWrite(fields, true),
        ...(retranslate ? { needsTranslation: true } : {}),
        updatedAt: FieldValue.serverTimestamp(),
        updatedBy: JOB,
      });
      for (const m of [...(old.months ?? []), ...fields.months]) months.add(m);
      result.updated++;
    } else {
      writer.create(snap.ref, {
        ...forWrite(fields, false),
        status: "published",
        needsTranslation: true, // FN-06이 번역
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
        updatedBy: JOB,
      });
      for (const m of fields.months) months.add(m);
      result.created++;
    }
  }
  await writer.close();

  result.months = [...months].sort();
  if (months.size > 0) await rebuildCalendars(months);
  return result;
}

/** 상세 호출 간격. 연달아 부르면 오류 23(초당 호출 한도 초과)이 남 (2026-12-14 확인) */
export const DETAIL_GAP_MS = 300;

/** 호출 사이에 최소 간격을 두는 함수로 감쌉니다 */
export function spaced<A extends unknown[], R>(fn: (...a: A) => Promise<R>, gapMs: number): (...a: A) => Promise<R> {
  // 차례대로 줄을 세우고, 앞 호출이 **실제로 시작한 시각**부터 gapMs를 기다립니다.
  // (예약 시각을 미리 정해 두면 앞 타이머가 늦게 깰 때 뒤 호출과의 간격이 좁아짐)
  let queue: Promise<void> = Promise.resolve();
  let lastStart = -Infinity;
  return (...args: A) => {
    const turn = queue.then(async () => {
      const wait = lastStart + gapMs - Date.now();
      if (wait > 0) await new Promise((r) => setTimeout(r, wait));
      lastStart = Date.now();
    });
    queue = turn;
    return turn.then(() => fn(...args));
  };
}

export function cultureClient(key: string): CultureClient | null {
  if (!key) return null;
  return {
    list: () => fetchCultureExhibitions(key),
    detail: spaced((seq: string) => fetchCultureDetail(seq, key), DETAIL_GAP_MS),
  };
}

export function kakaoClient(key: string): Kakao | null {
  if (!key) return null;
  return { area: (p) => areaFromPoint(p, key), address: (p) => addressFromPoint(p, key) };
}

export const collectExhibitions = onSchedule(
  {
    schedule: "0 5 * * *",
    timeZone: "Asia/Seoul",
    secrets: [SEOUL_OPENAPI_KEY, KAKAO_REST_KEY, DATA_GO_KR_KEY],
    retryCount: 1,
    timeoutSeconds: 540,
    memory: "512MiB",
  },
  async (event) => {
    // 같은 예정 시각의 실행은 한 번만, 실패한 실행은 재시도 허용 (lib/job-run.ts)
    const run = await startRun("collectExhibitions", event.scheduleTime);
    if (!run) {
      logger.info("이미 처리했거나 처리 중인 실행이라 건너뜀", { scheduleTime: event.scheduleTime });
      return;
    }

    try {
      const result = await collectExhibitionsOnce({
        seoulKey: SEOUL_OPENAPI_KEY.value(),
        culture: cultureClient(DATA_GO_KR_KEY.value()),
        kakao: kakaoClient(KAKAO_REST_KEY.value()),
      });
      logger.info("전시 수집 완료", result);
      await run.update({ finishedAt: FieldValue.serverTimestamp(), result });
    } catch (err) {
      logger.error("전시 수집 실패", { err: String(err) });
      await run.update({ finishedAt: FieldValue.serverTimestamp(), error: String(err) });
      throw err; // retryCount: 1 → error가 남아 있어 재시도는 진행됨
    }
  },
);
