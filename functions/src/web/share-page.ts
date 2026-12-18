import { getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { onRequest } from "firebase-functions/https";
import regionsJson from "../../../shared/regions.json";
import { seoulToday } from "../jobs/seoul-events";

/**
 * WEB-01 공유 페이지 `/e/{eventId}` (api.md 4절).
 * 앱의 공유 문구 링크가 여기로 옵니다. 앱이 없어도 행사 정보를 보고, 카카오톡·문자는
 * 이 페이지의 미리보기(OG) 태그로 카드를 만듭니다. Hosting(share 사이트)이 이 함수로 넘기고 CDN이 캐시합니다.
 */

/** 공유 사이트 설정. 도메인을 사서 연결하면 origin만 바꾸고 앱의 AppLinks.shareBase도 함께 바꿉니다. */
export const SITE = {
  origin: "https://offhour-2026.web.app",
  /** App Store Connect > 앱 정보 > Apple ID(숫자). 비어 있으면 iOS는 스토어 대신 안내 페이지 */
  appStoreId: "6847169370",
  /** Google Play 패키지 이름. 비어 있으면 안드로이드 설치 버튼 숨김 */
  playPackage: "app.offhour",
  legalBase: "https://charlieoppa86.github.io/offhour",
  /** 검색엔진 소유 확인 태그 값 (첫 화면 <head>에 들어감, docs/aso.md 5절) */
  verification: {
    google: "wsu-pv6YSt0IwmOoprLFDiJtY9wW1OSzFACz5ArMM-4",
    naver: "1cf2306165b7fe8fad6d19a180b10831290d9ba7",
  },
} as const;

/** 앱 푸시 링크와 같은 행사 ID 모양 (shared/push-schema.ts `PUSH_LINK_PATTERN`) */
const EVENT_ID = /^[A-Za-z0-9_-]{1,128}$/;

export const REGION_NAMES: Record<string, string> = Object.fromEntries(
  (regionsJson as { regions: { code: string; name: string }[] }).regions.map((r) => [r.code, r.name]),
);

export type ShareEvent = {
  id: string;
  title: string;
  brand?: string;
  category: "popup" | "exhibition" | "fair";
  region: string;
  startDate: string; // YYYY-MM-DD
  endDate: string;
  address: string;
  openingHours?: string;
  imageUrl?: string;
  officialUrl?: string;
  sourceName: string;
};

export type RelatedEvent = Pick<ShareEvent, "id" | "title" | "category" | "startDate" | "endDate" | "imageUrl">;

/** HTML 글자·속성 값 이스케이프. 행사 정보는 공공 API·관리자 입력이라 그대로 넣지 않습니다. */
export function esc(s: string): string {
  return s
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

/** http(s) 주소만 통과 (javascript: 같은 주소가 링크·이미지에 들어가지 않게) */
export function safeUrl(u: string | undefined, httpsOnly = false): string | undefined {
  if (!u) return undefined;
  try {
    const url = new URL(u);
    if (url.protocol === "https:" || (!httpsOnly && url.protocol === "http:")) return url.toString();
  } catch {
    // 주소 모양이 아님
  }
  return undefined;
}

const md = (ymd: string) => {
  const [, m, d] = ymd.split("-");
  return `${Number(m)}.${Number(d)}`;
};

/** 기간 글자. 해를 넘기면 연도를 붙임 ("12.1 ~ 12.20" / "2023.6.15 ~ 2027.5.30") */
export function period(start: string, end: string, sep = " ~ "): string {
  if (start.slice(0, 4) === end.slice(0, 4)) return `${md(start)}${sep}${md(end)}`;
  const ymd = (x: string) => `${x.slice(0, 4)}.${md(x)}`;
  return `${ymd(start)}${sep}${ymd(end)}`;
}

/** 서울 날짜 문자열 사이의 일수 (b - a) */
function daysBetween(a: string, b: string): number {
  return Math.round((Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86_400_000);
}

/** 상태 배지: 시작 전 / D-n / 오늘 마감 / 끝난 행사 */
export function badge(e: Pick<ShareEvent, "startDate" | "endDate">, today: string): string {
  if (e.endDate < today) return "끝난 행사";
  if (e.startDate > today) return `${md(e.startDate)} 시작`;
  const left = daysBetween(today, e.endDate);
  return left === 0 ? "오늘 마감" : `D-${left}`;
}

export const CATEGORY_NAMES: Record<ShareEvent["category"], string> = { popup: "팝업", exhibition: "전시", fair: "박람회" };
export const categoryName = (c: ShareEvent["category"]) => CATEGORY_NAMES[c] ?? "팝업";

export function pageTitle(e: ShareEvent): string {
  const region = REGION_NAMES[e.region];
  return `${e.title} ${region ? `${region} ` : ""}${categoryName(e.category)} (${period(e.startDate, e.endDate, "~")}) | 오프아워`;
}

export function pageDescription(e: ShareEvent): string {
  return [
    period(e.startDate, e.endDate),
    e.address,
    e.openingHours,
  ].filter(Boolean).join(" · ");
}

/** 어디서 온 설치인지 (Google Play 설치 리퍼러 utm_source). 영문·숫자·_- 만 */
const SOURCE = /^[a-z0-9_-]{1,32}$/i;

export function appStoreUrl(): string | undefined {
  return SITE.appStoreId ? `https://apps.apple.com/kr/app/id${SITE.appStoreId}` : undefined;
}

export function playStoreUrl(from?: string): string | undefined {
  if (!SITE.playPackage) return undefined;
  const src = from && SOURCE.test(from) ? from : undefined;
  const referrer = src ? `&referrer=${encodeURIComponent(`utm_source=${src}&utm_medium=web`)}` : "";
  return `https://play.google.com/store/apps/details?id=${SITE.playPackage}${referrer}`;
}

/** 기기 종류 (User-Agent). iPadOS Safari는 Mac처럼 보여서 desktop으로 나옴 → 두 스토어 버튼 페이지 */
export function deviceOf(userAgent: string | undefined): "ios" | "android" | "desktop" {
  const ua = userAgent ?? "";
  if (/android/i.test(ua)) return "android";
  if (/iphone|ipad|ipod/i.test(ua)) return "ios";
  return "desktop";
}

/** /app?from=… → 기기에 맞는 스토어 주소. 모르는 기기(PC 등)는 null → 두 스토어 버튼 페이지 */
export function storeRedirect(userAgent: string | undefined, from?: string): string | null {
  const device = deviceOf(userAgent);
  if (device === "ios") return appStoreUrl() ?? null;
  if (device === "android") return playStoreUrl(from) ?? null;
  return null;
}

/**
 * 설치 버튼 하나: /app 으로 보내 서버가 기기에 맞는 스토어로 연결 (iPhone·iPad → App Store, Android → Google Play).
 * PC에서는 /app 이 두 스토어 버튼 페이지를 보여 줌. [from]은 설치 경로 구분 (share: 공유 페이지, web: 검색 목록)
 */
export function storeButtons(from = "web"): string {
  if (!appStoreUrl() && !playStoreUrl()) return "";
  return `<a class="btn primary" href="/app?from=${encodeURIComponent(from)}">오프아워 앱 받기</a>`;
}

/** 두 스토어 버튼 (PC에서 /app 을 열었을 때) */
export function bothStoreButtons(from?: string): string {
  const ios = appStoreUrl();
  const android = playStoreUrl(from);
  return [
    ios ? `<a class="btn primary" href="${esc(ios)}">App Store에서 받기</a>` : "",
    android ? `<a class="btn" href="${esc(android)}">Google Play에서 받기</a>` : "",
  ].join("");
}

export const CSS = `
:root{color-scheme:dark}
*{box-sizing:border-box}
body{margin:0;background:#0F0F12;color:#F5F5F7;font-family:Pretendard,-apple-system,BlinkMacSystemFont,"Apple SD Gothic Neo","Noto Sans KR",sans-serif;line-height:1.5;-webkit-font-smoothing:antialiased}
main{max-width:480px;margin:0 auto;padding:0 0 40px}
header{display:flex;align-items:center;gap:8px;padding:14px 20px}
header img{border-radius:7px}
header a{color:#F5F5F7;text-decoration:none;font-weight:700}
.hero{display:block;width:100%;height:auto;aspect-ratio:4/5;object-fit:cover;background:#1C1C22}
.body{padding:20px}
.chips{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px}
.chip{font-size:13px;font-weight:600;padding:3px 10px;border-radius:999px;background:#24242B;color:#A1A1AA}
.chip.hot{background:#D4FF3A;color:#0F0F12}
.chip.ended{background:#2C2C34;color:#8B8B94}
h1{font-size:24px;line-height:1.3;margin:0 0 4px}
.brand{color:#A1A1AA;margin:0 0 18px}
dl{margin:0 0 20px;display:grid;grid-template-columns:72px 1fr;gap:10px 12px}
dt{color:#8B8B94;font-size:14px}
dd{margin:0;font-size:15px;word-break:keep-all;overflow-wrap:anywhere}
a{color:#D4FF3A}
.maps{display:flex;gap:8px;margin:0 0 24px}
.btn{display:block;flex:1;text-align:center;padding:13px 16px;border-radius:12px;border:1px solid #44444F;color:#F5F5F7;text-decoration:none;font-weight:600;font-size:15px}
.btn.primary{background:#D4FF3A;border-color:#D4FF3A;color:#0F0F12}
.cta{display:flex;flex-direction:column;gap:8px;margin:8px 0 0}
.notice{background:#1C1C22;border-radius:12px;padding:14px 16px;margin:0 0 20px}
.related{list-style:none;padding:0;margin:8px 0 24px}
.related li{border-top:1px solid #2E2E36}
.related a{display:block;padding:12px 0;color:#F5F5F7;text-decoration:none}
.related small{display:block;color:#8B8B94}
.list{list-style:none;padding:0;margin:8px 0 28px}
.list li{border-top:1px solid #2E2E36}
.list a{display:flex;gap:12px;align-items:center;padding:12px 0;color:#F5F5F7;text-decoration:none}
.list img,.list .noimg{flex:none;width:56px;height:70px;border-radius:8px;object-fit:cover;background:#1C1C22}
.list b{display:block;font-size:15px;line-height:1.35;word-break:keep-all;overflow-wrap:anywhere}
.list small{display:block;color:#8B8B94;font-size:13px;margin-top:2px}
.list .d{color:#D4FF3A;font-weight:600}
h2{font-size:17px;margin:20px 0 0}
.lead{color:#A1A1AA;margin:0 0 8px}
.nav{display:flex;gap:6px;flex-wrap:wrap;margin:0 0 8px}
.nav a{font-size:13px;font-weight:600;padding:5px 11px;border-radius:999px;background:#24242B;color:#C4C4CC;text-decoration:none}
.nav a.on{background:#D4FF3A;color:#0F0F12}
.more{display:inline-block;margin:-16px 0 20px;font-size:14px}
.chip a,a.chip{color:inherit;text-decoration:none}
footer{padding:24px 20px 0;color:#8B8B94;font-size:12px}
footer a{color:#8B8B94}
`;

export function shell(opts: { title: string; head: string; body: string }): string {
  return `<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>${esc(opts.title)}</title>
${opts.head}
<link rel="icon" href="/brand/app-icon.png">
<style>${CSS}</style>
</head>
<body>
<main>
<header><img src="/brand/app-icon.png" width="28" height="28" alt=""><a href="/">오프아워</a></header>
${opts.body}
<footer>
행사 정보는 공식 채널과 공공데이터를 바탕으로 정리했어요. 방문 전 공식 채널에서 한 번 더 확인해 주세요.<br>
<a href="${SITE.legalBase}/sources/">데이터 출처</a> · <a href="${SITE.legalBase}/terms/">이용약관</a> · <a href="${SITE.legalBase}/privacy/">개인정보 처리방침</a>
</footer>
</main>
</body>
</html>`;
}

/** JSON-LD 안에 `</script>`가 끼어들지 않게 `<`를 유니코드로 */
export const jsonLd = (data: unknown) => JSON.stringify(data).replace(/</g, "\\u003c");

/** 행사 페이지 HTML. 순수 함수라 테스트에서 바로 확인합니다. */
export function renderEventPage(e: ShareEvent, today: string, related: RelatedEvent[] = []): string {
  const url = `${SITE.origin}/e/${encodeURIComponent(e.id)}`;
  const title = pageTitle(e);
  const description = pageDescription(e);
  const image = safeUrl(e.imageUrl, true);
  const ogImage = image ?? `${SITE.origin}/brand/app-icon.png`;
  const official = safeUrl(e.officialUrl);
  const ended = e.endDate < today;
  const region = REGION_NAMES[e.region];
  const status = badge(e, today);
  const q = encodeURIComponent(e.address || e.title);

  const head = [
    `<meta name="description" content="${esc(description)}">`,
    `<link rel="canonical" href="${esc(url)}">`,
    `<meta property="og:type" content="website">`,
    `<meta property="og:site_name" content="오프아워">`,
    `<meta property="og:locale" content="ko_KR">`,
    `<meta property="og:url" content="${esc(url)}">`,
    `<meta property="og:title" content="${esc(`${e.title} (${period(e.startDate, e.endDate, "~")})`)}">`,
    `<meta property="og:description" content="${esc(description)}">`,
    `<meta property="og:image" content="${esc(ogImage)}">`,
    `<meta name="twitter:card" content="summary_large_image">`,
    SITE.appStoreId ? `<meta name="apple-itunes-app" content="app-id=${esc(SITE.appStoreId)}">` : "",
    `<script type="application/ld+json">${jsonLd({
      "@context": "https://schema.org",
      "@type": "Event",
      name: e.title,
      startDate: e.startDate,
      endDate: e.endDate,
      eventStatus: "https://schema.org/EventScheduled",
      eventAttendanceMode: "https://schema.org/OfflineEventAttendanceMode",
      location: { "@type": "Place", name: e.address, address: e.address },
      ...(image ? { image: [image] } : {}),
      ...(e.brand ? { organizer: { "@type": "Organization", name: e.brand } } : {}),
      url,
    })}</script>`,
    `<script type="application/ld+json">${jsonLd({
      "@context": "https://schema.org",
      "@type": "BreadcrumbList",
      itemListElement: [
        { "@type": "ListItem", position: 1, name: "오프아워", item: `${SITE.origin}/` },
        { "@type": "ListItem", position: 2, name: `서울 ${categoryName(e.category)}`, item: `${SITE.origin}/${e.category}` },
        ...(region ? [{ "@type": "ListItem", position: 3, name: `${region} ${categoryName(e.category)}`, item: `${SITE.origin}/${e.category}/${e.region}` }] : []),
        { "@type": "ListItem", position: region ? 4 : 3, name: e.title, item: url },
      ],
    })}</script>`,
  ].filter(Boolean).join("\n");

  const rows = [
    ["기간", period(e.startDate, e.endDate)],
    ["장소", e.address],
    ["운영 시간", e.openingHours ?? "공식 채널에서 확인해 주세요"],
    ["정보 출처", e.sourceName],
  ].filter(([, v]) => v);

  const relatedHtml = ended && related.length > 0
    ? `<h2 style="font-size:17px;margin:0">${esc(region ?? "같은 지역")}에서 지금 열리는 행사</h2>
<ul class="related">${related.map((r) => `<li><a href="/e/${encodeURIComponent(r.id)}">${esc(r.title)}<small>${categoryName(r.category)} · ${period(r.startDate, r.endDate)}</small></a></li>`).join("")}</ul>`
    : "";

  const body = `${image ? `<img class="hero" src="${esc(image)}" width="480" height="600" alt="${esc(e.title)} 대표 이미지">` : ""}
<div class="body">
<div class="chips"><a class="chip" href="/${e.category}">${categoryName(e.category)}</a>${region ? `<a class="chip" href="/${e.category}/${encodeURIComponent(e.region)}">${esc(region)}</a>` : ""}<span class="chip ${ended ? "ended" : status.startsWith("D-") || status === "오늘 마감" ? "hot" : ""}">${esc(status)}</span></div>
<h1>${esc(e.title)}</h1>
${e.brand ? `<p class="brand">${esc(e.brand)}</p>` : `<div style="height:14px"></div>`}
${ended ? `<p class="notice">끝난 행사예요. 오프아워 앱에서 지금 열리는 전시·팝업을 찾아보세요.</p>` : ""}
<dl>${rows.map(([k, v]) => `<dt>${esc(k)}</dt><dd>${esc(v)}</dd>`).join("")}</dl>
${official ? `<p style="margin:0 0 16px"><a href="${esc(official)}" rel="nofollow noopener" target="_blank">공식 페이지 열기 ↗</a></p>` : ""}
${ended ? "" : `<div class="maps"><a class="btn" href="https://map.naver.com/p/search/${q}">네이버 지도</a><a class="btn" href="https://map.kakao.com/?q=${q}">카카오맵</a></div>`}
${relatedHtml}
<div class="cta">${storeButtons("share")}</div>
</div>`;

  return shell({ title, head, body });
}

export function renderNotFound(): string {
  return shell({
    title: "찾을 수 없는 행사예요 | 오프아워",
    head: `<meta name="robots" content="noindex">`,
    body: `<div class="body"><h1>찾을 수 없는 행사예요</h1>
<p class="brand">행사가 내려갔거나 주소가 바뀌었을 수 있어요.</p>
<div class="cta">${storeButtons("share")}</div></div>`,
  });
}

/** Firestore 문서 → ShareEvent. 필수 값이 없으면 null (404로 처리) */
export function toShareEvent(id: string, d: Record<string, unknown> | undefined): ShareEvent | null {
  if (!d || d.status !== "published") return null;
  const str = (k: string) => (typeof d[k] === "string" && (d[k] as string).trim() ? (d[k] as string).trim() : undefined);
  const title = str("title"), startDate = str("startDate"), endDate = str("endDate");
  if (!title || !startDate || !endDate) return null;
  return {
    id,
    title,
    brand: str("brand"),
    category: d.category === "exhibition" || d.category === "fair" ? d.category : "popup",
    region: str("region") ?? "",
    startDate,
    endDate,
    address: str("address") ?? "",
    openingHours: str("openingHours"),
    imageUrl: str("imageUrl"),
    officialUrl: str("officialUrl"),
    sourceName: str("sourceName") ?? "",
  };
}

/** 끝난 행사 페이지 아래에 보여 줄, 같은 지역에서 오늘 열리는 행사 (이번 달 묶음에서 최대 3개) */
async function relatedOngoing(e: ShareEvent, today: string): Promise<RelatedEvent[]> {
  const snap = await getFirestore().doc(`calendars/${today.slice(0, 7)}`).get();
  const items = (snap.get("items") as (RelatedEvent & { region?: string })[] | undefined) ?? [];
  return items
    .filter((r) => r.region === e.region && r.id !== e.id && r.startDate <= today && r.endDate >= today)
    .sort((a, b) => a.endDate.localeCompare(b.endDate))
    .slice(0, 3);
}

export const ssrEvent = onRequest({ memory: "256MiB", concurrency: 40 }, async (req, res) => {
  const id = decodeURIComponent(req.path.replace(/^\/e\//, "").replace(/\/$/, ""));
  res.set("Content-Type", "text/html; charset=utf-8");
  const notFound = () => {
    res.set("Cache-Control", "public, max-age=60, s-maxage=300");
    res.status(404).send(renderNotFound());
  };
  if (req.method !== "GET" && req.method !== "HEAD") {
    res.status(405).send("");
    return;
  }
  if (!EVENT_ID.test(id)) return notFound();
  try {
    const snap = await getFirestore().doc(`events/${id}`).get();
    const event = toShareEvent(id, snap.data());
    if (!event) return notFound();
    const today = seoulToday();
    const related = event.endDate < today ? await relatedOngoing(event, today) : [];
    res.set("Cache-Control", "public, max-age=300, s-maxage=3600");
    res.status(200).send(renderEventPage(event, today, related));
  } catch (err) {
    logger.error("공유 페이지 만들기 실패", { id, err: String(err) });
    res.set("Cache-Control", "no-store");
    res.status(500).send(renderNotFound());
  }
});
