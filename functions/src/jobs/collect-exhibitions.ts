import { FieldValue, GeoPoint, getFirestore, Timestamp, type DocumentData } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { defineSecret } from "firebase-functions/params";
import { onSchedule } from "firebase-functions/scheduler";
import { AREA_RULES, regionFromArea, regionFromGuOnly, type Area } from "../../../shared/region-areas";
import { rebuildCalendars } from "../lib/calendars";
import { monthsBetween, searchTokens } from "../lib/event-fields";
import { addressFromPoint, areaFromPoint } from "../lib/kakao";
import {
  displayAddress,
  fallbackAddress,
  fetchSeoulExhibitions,
  seoulToday,
  toExhibition,
  type Exhibition,
} from "./seoul-events";

/**
 * FN-01 전시 자동 수집 (api.md 5-1). 매일 05:00 (서울).
 *
 * 서울시 문화행사(EXT-01) 전시/미술 → 지난 행사 제외 → 지역 판정(11개 밖은 저장 안 함)
 * → events/seoul_api_{cultcode}에 새로 만들기·갱신 → 바뀐 달의 월 묶음을 한 번에 다시 만듦.
 *
 * 지켜야 할 것
 * - 운영자가 숨김·삭제한 행사는 다시 공개하지 않음 (status는 처음 만들 때만 정함)
 * - 운영자가 관리자 웹에서 고친 행사(updatedBy가 이 작업이 아님)는 덮어쓰지 않음
 * - 좌표가 그대로면 카카오를 다시 부르지 않음 (지역·주소 재사용)
 */

const SEOUL_OPENAPI_KEY = defineSecret("SEOUL_OPENAPI_KEY");
const KAKAO_REST_KEY = defineSecret("KAKAO_REST_KEY");

export const JOB = "job:collect-exhibitions";
const SOURCE = "seoul_api";
const SOURCE_NAME = "서울문화포털";
const JOB_RUN_TTL_DAYS = 30; // db.md 8절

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
export function eventFields(ex: Exhibition, place: { region: string; address: string }) {
  return {
    title: ex.title,
    brand: ex.brand ?? null,
    category: "exhibition",
    region: place.region,
    startDate: ex.startDate,
    endDate: ex.endDate,
    months: monthsBetween(ex.startDate, ex.endDate),
    openingHours: ex.openingHours ?? null,
    address: place.address,
    geo: ex.point ? new GeoPoint(ex.point.lat, ex.point.lng) : null,
    imageUrl: ex.imageUrl ?? null,
    officialUrl: ex.officialUrl ?? null,
    sourceName: SOURCE_NAME,
    source: SOURCE,
    sourceId: ex.sourceId,
    searchTokens: searchTokens(ex.title, ex.brand),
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
  fetched: number;
  created: number;
  updated: number;
  unchanged: number;
  skipped: Record<string, number>;
  kakaoCalls: number;
  months: string[];
};

export async function collectExhibitionsOnce(opts: {
  seoulKey: string;
  kakao: Kakao | null;
  today?: string;
  fetchRows?: typeof fetchSeoulExhibitions;
}): Promise<CollectResult> {
  const today = opts.today ?? seoulToday();
  const rows = await (opts.fetchRows ?? fetchSeoulExhibitions)(opts.seoulKey);

  const result: CollectResult = { fetched: rows.length, created: 0, updated: 0, unchanged: 0, skipped: {}, kakaoCalls: 0, months: [] };
  const skip = (reason: string) => (result.skipped[reason] = (result.skipped[reason] ?? 0) + 1);

  // 같은 cultcode가 두 번 오면 앞의 것(최근 등록)만
  const items = new Map<string, Exhibition>();
  for (const row of rows) {
    const ex = toExhibition(row, today);
    if (typeof ex === "string") skip(ex);
    else if (items.has(ex.sourceId)) skip("duplicate");
    else items.set(ex.sourceId, ex);
  }
  if (items.size === 0) return result;

  const db = getFirestore();
  const refs = [...items.keys()].map((id) => db.doc(`events/${SOURCE}_${id}`));
  const snaps = await db.getAll(...refs);
  const months = new Set<string>();
  const writer = db.bulkWriter();

  for (const snap of snaps) {
    const ex = items.get(snap.id.slice(SOURCE.length + 1))!;
    const old = snap.exists ? snap.data() : undefined;

    if (old && old.updatedBy !== JOB) {
      skip("edited-by-admin");
      continue;
    }

    const place = await resolvePlace(ex, old, opts.kakao);
    result.kakaoCalls += place.kakaoCalls;
    if (place.status !== "ok") {
      skip(place.status); // outside: 11개 지역 밖 / unresolved: 동을 몰라 판정 못 함 (다음 실행에 재시도)
      continue;
    }

    const fields = eventFields(ex, place);
    if (old) {
      if (!hasChanges(fields, old)) {
        result.unchanged++;
        continue;
      }
      writer.update(snap.ref, { ...forWrite(fields, true), updatedAt: FieldValue.serverTimestamp(), updatedBy: JOB });
      for (const m of [...(old.months ?? []), ...fields.months]) months.add(m);
      result.updated++;
    } else {
      writer.create(snap.ref, {
        ...forWrite(fields, false),
        status: "published",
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

export function kakaoClient(key: string): Kakao | null {
  if (!key) return null;
  return { area: (p) => areaFromPoint(p, key), address: (p) => addressFromPoint(p, key) };
}

export const collectExhibitions = onSchedule(
  {
    schedule: "0 5 * * *",
    timeZone: "Asia/Seoul",
    secrets: [SEOUL_OPENAPI_KEY, KAKAO_REST_KEY],
    retryCount: 1,
    timeoutSeconds: 540,
    memory: "512MiB",
  },
  async (event) => {
    // 같은 예정 시각의 실행은 한 번만 (db.md 2-10). 실패로 끝난 실행은 재시도를 허용합니다.
    const db = getFirestore();
    const run = db.doc(`jobRuns/collectExhibitions_${event.scheduleTime}`);
    const proceed = await db.runTransaction(async (tx) => {
      const prev = await tx.get(run);
      if (prev.exists && !prev.get("error")) return false;
      tx.set(run, {
        name: "collectExhibitions",
        scheduledAt: Timestamp.fromDate(new Date(event.scheduleTime)),
        startedAt: FieldValue.serverTimestamp(),
        attempts: (prev.get("attempts") ?? 0) + 1,
        expireAt: Timestamp.fromMillis(Date.now() + JOB_RUN_TTL_DAYS * 86_400_000),
      });
      return true;
    });
    if (!proceed) {
      logger.info("이미 처리했거나 처리 중인 실행이라 건너뜀", { scheduleTime: event.scheduleTime });
      return;
    }

    try {
      const result = await collectExhibitionsOnce({
        seoulKey: SEOUL_OPENAPI_KEY.value(),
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
