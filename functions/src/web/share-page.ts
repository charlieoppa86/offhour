import { getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { onRequest } from "firebase-functions/https";
import regionsJson from "../../../shared/regions.json";
import { seoulToday } from "../jobs/seoul-events";
import {
  alternateLinks,
  CATEGORY_I18N,
  HTML_LANG,
  I18N_KEY,
  langPrefix,
  OG_LOCALE,
  REGION_I18N,
  splitLang,
  WEB_TEXT,
  type WebLang,
} from "./web-i18n";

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
  /** 행사 문서 i18n (다국어 2단계): {en: {title, openingHours}} */
  i18n?: Record<string, { title?: string; openingHours?: string } | undefined>;
};

/** 월 묶음 요약 (i18n은 언어별 제목 {en: "..."}) */
export type RelatedEvent = Pick<ShareEvent, "id" | "title" | "category" | "startDate" | "endDate" | "imageUrl"> & {
  i18n?: Record<string, string | undefined>;
};

/** 웹 언어로 보여 줄 행사 제목·운영 시간 (번역이 없으면 원문) */
export function localized(e: ShareEvent, lang: WebLang): { title: string; openingHours?: string } {
  const key = I18N_KEY[lang];
  const t = key ? e.i18n?.[key] : undefined;
  return { title: t?.title || e.title, openingHours: e.openingHours ? t?.openingHours || e.openingHours : undefined };
}

/** 월 묶음 요약의 웹 언어 제목 */
export function localizedTitle(r: { title: string; i18n?: Record<string, string | undefined> }, lang: WebLang): string {
  const key = I18N_KEY[lang];
  return (key && r.i18n?.[key]) || r.title;
}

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
export function badge(e: Pick<ShareEvent, "startDate" | "endDate">, today: string, lang: WebLang = "ko"): string {
  const t = WEB_TEXT[lang];
  if (e.endDate < today) return t.badgeEnded;
  if (e.startDate > today) return t.badgeStarts(md(e.startDate));
  const left = daysBetween(today, e.endDate);
  return left === 0 ? t.badgeEndsToday : `D-${left}`;
}

export const CATEGORY_NAMES: Record<ShareEvent["category"], string> = CATEGORY_I18N.ko;
export const categoryName = (c: ShareEvent["category"], lang: WebLang = "ko") =>
  CATEGORY_I18N[lang][c] ?? CATEGORY_I18N[lang].popup;
export const regionName = (code: string, lang: WebLang = "ko"): string | undefined => REGION_I18N[lang][code];

export function pageTitle(e: ShareEvent, lang: WebLang = "ko"): string {
  const region = regionName(e.region, lang);
  const { title } = localized(e, lang);
  return `${title} ${region ? `${region} ` : ""}${categoryName(e.category, lang)} (${period(e.startDate, e.endDate, "~")}) | ${WEB_TEXT[lang].appName}`;
}

export function pageDescription(e: ShareEvent, lang: WebLang = "ko"): string {
  return [
    period(e.startDate, e.endDate),
    e.address,
    localized(e, lang).openingHours,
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
export function storeButtons(from = "web", lang: WebLang = "ko"): string {
  if (!appStoreUrl() && !playStoreUrl()) return "";
  return `<a class="btn primary" href="/app?from=${encodeURIComponent(from)}">${esc(WEB_TEXT[lang].getApp)}</a>`;
}

/** 두 스토어 버튼 (PC에서 /app 을 열었을 때) */
export function bothStoreButtons(from?: string, lang: WebLang = "ko"): string {
  const ios = appStoreUrl();
  const android = playStoreUrl(from);
  return [
    ios ? `<a class="btn primary" href="${esc(ios)}">${esc(WEB_TEXT[lang].appStore)}</a>` : "",
    android ? `<a class="btn" href="${esc(android)}">${esc(WEB_TEXT[lang].googlePlay)}</a>` : "",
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

/** 법적 문서 주소: 한국어 원문, 그 밖은 영문판 (legal/en) */
export const legalUrl = (doc: "sources" | "terms" | "privacy", lang: WebLang = "ko") =>
  `${SITE.legalBase}${lang === "ko" ? "" : "/en"}/${doc}/`;

export function shell(opts: { title: string; head: string; body: string; lang?: WebLang }): string {
  const lang = opts.lang ?? "ko";
  const t = WEB_TEXT[lang];
  return `<!doctype html>
<html lang="${HTML_LANG[lang]}">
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
<header><img src="/brand/app-icon.png" width="28" height="28" alt=""><a href="${langPrefix(lang) || "/"}">${esc(t.appName)}</a></header>
${opts.body}
<footer>
${esc(t.footer)}<br>
<a href="${legalUrl("sources", lang)}">${esc(t.dataSources)}</a> · <a href="${legalUrl("terms", lang)}">${esc(t.terms)}</a> · <a href="${legalUrl("privacy", lang)}">${esc(t.privacy)}</a>
</footer>
</main>
</body>
</html>`;
}

/** JSON-LD 안에 `</script>`가 끼어들지 않게 `<`를 유니코드로 */
export const jsonLd = (data: unknown) => JSON.stringify(data).replace(/</g, "\\u003c");

/** 행사 페이지 HTML. 순수 함수라 테스트에서 바로 확인합니다. [lang]: 웹 언어 (한국어는 /e/{id}, 그 밖은 /en/e/{id} 등) */
export function renderEventPage(e: ShareEvent, today: string, related: RelatedEvent[] = [], lang: WebLang = "ko"): string {
  const t = WEB_TEXT[lang];
  const pre = langPrefix(lang);
  const path = `/e/${encodeURIComponent(e.id)}`;
  const url = `${SITE.origin}${pre}${path}`;
  const { title: name, openingHours } = localized(e, lang);
  const title = pageTitle(e, lang);
  const description = pageDescription(e, lang);
  const image = safeUrl(e.imageUrl, true);
  const ogImage = image ?? `${SITE.origin}/brand/app-icon.png`;
  const official = safeUrl(e.officialUrl);
  const ended = e.endDate < today;
  const region = regionName(e.region, lang);
  const category = categoryName(e.category, lang);
  const status = badge(e, today, lang);
  const q = encodeURIComponent(e.address || e.title);

  const head = [
    `<meta name="description" content="${esc(description)}">`,
    `<link rel="canonical" href="${esc(url)}">`,
    alternateLinks(SITE.origin, path),
    `<meta property="og:type" content="website">`,
    `<meta property="og:site_name" content="${esc(t.appName)}">`,
    `<meta property="og:locale" content="${OG_LOCALE[lang]}">`,
    `<meta property="og:url" content="${esc(url)}">`,
    `<meta property="og:title" content="${esc(`${name} (${period(e.startDate, e.endDate, "~")})`)}">`,
    `<meta property="og:description" content="${esc(description)}">`,
    `<meta property="og:image" content="${esc(ogImage)}">`,
    `<meta name="twitter:card" content="summary_large_image">`,
    SITE.appStoreId ? `<meta name="apple-itunes-app" content="app-id=${esc(SITE.appStoreId)}">` : "",
    `<script type="application/ld+json">${jsonLd({
      "@context": "https://schema.org",
      "@type": "Event",
      name,
      startDate: e.startDate,
      endDate: e.endDate,
      eventStatus: "https://schema.org/EventScheduled",
      eventAttendanceMode: "https://schema.org/OfflineEventAttendanceMode",
      location: { "@type": "Place", name: e.address, address: e.address },
      ...(image ? { image: [image] } : {}),
      ...(e.brand ? { organizer: { "@type": "Organization", name: e.brand } } : {}),
      inLanguage: HTML_LANG[lang],
      url,
    })}</script>`,
    `<script type="application/ld+json">${jsonLd({
      "@context": "https://schema.org",
      "@type": "BreadcrumbList",
      itemListElement: [
        { "@type": "ListItem", position: 1, name: t.appName, item: `${SITE.origin}${pre || ""}/` },
        { "@type": "ListItem", position: 2, name: `${t.seoul} ${category}`, item: `${SITE.origin}${pre}/${e.category}` },
        ...(region ? [{ "@type": "ListItem", position: 3, name: t.regionCategory(region, category), item: `${SITE.origin}${pre}/${e.category}/${e.region}` }] : []),
        { "@type": "ListItem", position: region ? 4 : 3, name, item: url },
      ],
    })}</script>`,
  ].filter(Boolean).join("\n");

  const rows = [
    [t.period, period(e.startDate, e.endDate)],
    [t.place, e.address],
    [t.hours, openingHours ?? t.hoursUnknown],
    [t.source, e.sourceName],
  ].filter(([, v]) => v);

  const relatedHtml = ended && related.length > 0
    ? `<h2 style="font-size:17px;margin:0">${esc(t.relatedHeading(region))}</h2>
<ul class="related">${related.map((r) => `<li><a href="${pre}/e/${encodeURIComponent(r.id)}">${esc(localizedTitle(r, lang))}<small>${categoryName(r.category, lang)} · ${period(r.startDate, r.endDate)}</small></a></li>`).join("")}</ul>`
    : "";

  // 지도: 외국어 사용자는 Google 지도를 먼저 (네이버·카카오는 영어 지원이 약함)
  const naver = `<a class="btn" href="https://map.naver.com/p/search/${q}">${esc(t.naverMap)}</a>`;
  const kakao = `<a class="btn" href="https://map.kakao.com/?q=${q}">${esc(t.kakaoMap)}</a>`;
  const google = `<a class="btn" href="https://www.google.com/maps/search/?api=1&amp;query=${q}">${esc(t.googleMap)}</a>`;
  const maps = lang === "ko" ? naver + kakao : google + naver;

  const hot = status.startsWith("D-") || status === t.badgeEndsToday;
  const body = `${image ? `<img class="hero" src="${esc(image)}" width="480" height="600" alt="${esc(t.imageAlt(name))}">` : ""}
<div class="body">
<div class="chips"><a class="chip" href="${pre}/${e.category}">${category}</a>${region ? `<a class="chip" href="${pre}/${e.category}/${encodeURIComponent(e.region)}">${esc(region)}</a>` : ""}<span class="chip ${ended ? "ended" : hot ? "hot" : ""}">${esc(status)}</span></div>
<h1>${esc(name)}</h1>
${e.brand ? `<p class="brand">${esc(e.brand)}</p>` : `<div style="height:14px"></div>`}
${ended ? `<p class="notice">${esc(t.endedNotice)}</p>` : ""}
<dl>${rows.map(([k, v]) => `<dt>${esc(k)}</dt><dd>${esc(v)}</dd>`).join("")}</dl>
${official ? `<p style="margin:0 0 16px"><a href="${esc(official)}" rel="nofollow noopener" target="_blank">${esc(t.officialPage)}</a></p>` : ""}
${ended ? "" : `<div class="maps">${maps}</div>`}
${relatedHtml}
<div class="cta">${storeButtons("share", lang)}</div>
</div>`;

  return shell({ title, head, body, lang });
}

export function renderNotFound(lang: WebLang = "ko"): string {
  const t = WEB_TEXT[lang];
  return shell({
    title: `${t.notFoundTitle} | ${t.appName}`,
    head: `<meta name="robots" content="noindex">`,
    body: `<div class="body"><h1>${esc(t.notFoundTitle)}</h1>
<p class="brand">${esc(t.notFoundBody)}</p>
<div class="cta">${storeButtons("share", lang)}</div></div>`,
    lang,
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
    ...(d.i18n && typeof d.i18n === "object" ? { i18n: d.i18n as ShareEvent["i18n"] } : {}),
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
  // "/e/{id}" 또는 "/en/e/{id}" 등 (다국어 4단계)
  const { lang, rest } = splitLang(req.path);
  const id = decodeURIComponent(rest.replace(/^\/e\//, "").replace(/\/$/, ""));
  res.set("Content-Type", "text/html; charset=utf-8");
  const notFound = () => {
    res.set("Cache-Control", "public, max-age=60, s-maxage=300");
    res.status(404).send(renderNotFound(lang));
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
    res.status(200).send(renderEventPage(event, today, related, lang));
  } catch (err) {
    logger.error("공유 페이지 만들기 실패", { id, err: String(err) });
    res.set("Cache-Control", "no-store");
    res.status(500).send(renderNotFound(lang));
  }
});
