import { getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { onRequest } from "firebase-functions/https";
import { seoulToday } from "../jobs/seoul-events";
import {
  badge,
  bothStoreButtons,
  categoryName,
  esc,
  jsonLd,
  localizedTitle,
  period,
  REGION_NAMES,
  regionName,
  renderNotFound,
  safeUrl,
  shell,
  SITE,
  storeButtons,
  storeRedirect,
  type ShareEvent,
} from "./share-page";
import {
  alternateLinks,
  CATEGORY_KEYWORD_I18N,
  HTML_LANG,
  langPrefix,
  OG_LOCALE,
  splitLang,
  WEB_LANGS,
  WEB_TEXT,
  type WebLang,
} from "./web-i18n";

/**
 * WEB-02 검색 유입용 목록 페이지와 사이트맵 (2026-12-18, api.md 4절).
 * "성수 팝업스토어", "서울 전시회 일정" 같은 검색에 걸리도록 공유 사이트에 지역·종류별 목록을 둡니다.
 *
 *   /                      서울 전체: 종류별 곧 끝나는 곳 + 지역 바로가기
 *   /popup, /exhibition, /fair            서울 전체 종류별 목록
 *   /popup/seongsu 등      지역 × 종류 목록
 *   /sitemap.xml           위 목록(행사가 있는 것만) + 지금·곧 열리는 행사 페이지
 *   /app?from=share        설치 버튼: 기기에 맞는 스토어로 이동 (PC는 두 스토어 버튼). 인스타 프로필 링크로도 씀
 *
 * 다국어 (4단계, 2026-12-18): 같은 주소 앞에 /en·/ja·/zh-hans·/zh-hant. 행사 제목은 월 묶음의 번역 제목, 없으면 원문.
 * 페이지마다 언어별 주소를 hreflang으로 알리고, 사이트맵에도 언어별 주소를 넣습니다.
 *
 * 데이터는 앱 홈과 같은 월 묶음(calendars/{이번 달}, {다음 달}) 2개만 읽고, CDN이 1시간 캐시합니다.
 * 행사가 없는 목록은 얇은 페이지라 검색에서 빼도록 noindex.
 */

type Category = ShareEvent["category"];
export type ListItem = Pick<ShareEvent, "id" | "title" | "category" | "region" | "startDate" | "endDate" | "imageUrl"> & {
  /** 언어별 제목 {en: "..."} (월 묶음, 다국어 2단계) */
  i18n?: Record<string, string | undefined>;
};

export const CATEGORIES: Category[] = ["popup", "exhibition", "fair"];
/** 검색어에 맞춘 종류 이름 (페이지 제목·제목줄) */
export const CATEGORY_KEYWORDS: Record<Category, string> = CATEGORY_KEYWORD_I18N.ko;
export const REGIONS = Object.keys(REGION_NAMES);
/** 곧 열릴 곳은 이 기간 안에 시작하는 것만 */
const UPCOMING_DAYS = 45;

export function addDays(ymd: string, days: number): string {
  const d = new Date(`${ymd}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

export function nextMonth(ym: string): string {
  const [y, m] = ym.split("-").map(Number);
  return m === 12 ? `${y + 1}-01` : `${y}-${String(m + 1).padStart(2, "0")}`;
}

/** 월 묶음 요약들 → 지금 열린 것과 곧 열릴 것 (같은 행사는 하나) */
export function upcomingItems(items: ListItem[], today: string): ListItem[] {
  const until = addDays(today, UPCOMING_DAYS);
  const byId = new Map<string, ListItem>();
  for (const it of items) {
    if (!it?.id || !it.title || !it.startDate || !it.endDate) continue;
    if (it.endDate < today || it.startDate > until) continue;
    byId.set(it.id, it);
  }
  return [...byId.values()];
}

/** 지금 열린 곳(끝나는 날 빠른 순)과 곧 열릴 곳(시작일 빠른 순) */
export function splitByStatus(items: ListItem[], today: string): { ongoing: ListItem[]; soon: ListItem[] } {
  const ongoing = items.filter((i) => i.startDate <= today).sort((a, b) => a.endDate.localeCompare(b.endDate) || a.title.localeCompare(b.title));
  const soon = items.filter((i) => i.startDate > today).sort((a, b) => a.startDate.localeCompare(b.startDate) || a.title.localeCompare(b.title));
  return { ongoing, soon };
}

const monthDay = (ymd: string, lang: WebLang = "ko") =>
  WEB_TEXT[lang].monthDay(Number(ymd.slice(5, 7)), Number(ymd.slice(8, 10)));
const listPath = (c: Category, region?: string) => (region ? `/${c}/${region}` : `/${c}`);

function itemHtml(i: ListItem, today: string, lang: WebLang): string {
  const img = safeUrl(i.imageUrl, true);
  const meta = [categoryName(i.category, lang), regionName(i.region, lang), period(i.startDate, i.endDate)].filter(Boolean).join(" · ");
  return `<li><a href="${langPrefix(lang)}/e/${encodeURIComponent(i.id)}">${img ? `<img src="${esc(img)}" width="56" height="70" alt="" loading="lazy">` : `<span class="noimg"></span>`}<span><b>${esc(localizedTitle(i, lang))}</b><small>${esc(meta)} · <span class="d">${esc(badge(i, today, lang))}</span></small></span></a></li>`;
}

function listSection(title: string, items: ListItem[], today: string, lang: WebLang): string {
  if (items.length === 0) return "";
  return `<h2>${esc(title)}</h2><ul class="list">${items.map((i) => itemHtml(i, today, lang)).join("")}</ul>`;
}

function itemListLd(name: string, url: string, items: ListItem[], lang: WebLang): string {
  return `<script type="application/ld+json">${jsonLd({
    "@context": "https://schema.org",
    "@type": "ItemList",
    name,
    url,
    inLanguage: HTML_LANG[lang],
    numberOfItems: items.length,
    itemListElement: items.slice(0, 50).map((i, n) => ({
      "@type": "ListItem",
      position: n + 1,
      url: `${SITE.origin}${langPrefix(lang)}/e/${encodeURIComponent(i.id)}`,
      name: localizedTitle(i, lang),
    })),
  })}</script>`;
}

function metaTags(opts: { title: string; description: string; url: string; path: string; index: boolean; lang: WebLang }): string {
  return [
    `<meta name="description" content="${esc(opts.description)}">`,
    `<link rel="canonical" href="${esc(opts.url)}">`,
    alternateLinks(SITE.origin, opts.path),
    opts.index ? "" : `<meta name="robots" content="noindex">`,
    `<meta property="og:type" content="website">`,
    `<meta property="og:site_name" content="${esc(WEB_TEXT[opts.lang].appName)}">`,
    `<meta property="og:locale" content="${OG_LOCALE[opts.lang]}">`,
    `<meta property="og:url" content="${esc(opts.url)}">`,
    `<meta property="og:title" content="${esc(opts.title)}">`,
    `<meta property="og:description" content="${esc(opts.description)}">`,
    `<meta property="og:image" content="${SITE.origin}/brand/app-icon.png">`,
    SITE.appStoreId ? `<meta name="apple-itunes-app" content="app-id=${esc(SITE.appStoreId)}">` : "",
  ].filter(Boolean).join("\n");
}

const appPitch = (lang: WebLang) =>
  `<p class="lead" style="margin-top:8px">${esc(WEB_TEXT[lang].appPitch)}</p><div class="cta">${storeButtons("web", lang)}</div>`;

/** 종류 탭 + 그 종류에 행사가 있는 지역 바로가기 */
function navHtml(all: ListItem[], category: Category, region: string | undefined, lang: WebLang): string {
  const pre = langPrefix(lang);
  const cats = CATEGORIES.map(
    (c) =>
      `<a href="${pre}${listPath(c, region && all.some((i) => i.category === c && i.region === region) ? region : undefined)}"${c === category ? ` class="on"` : ""}>${categoryName(c, lang)}</a>`,
  ).join("");
  const regions = REGIONS.filter((r) => all.some((i) => i.category === category && i.region === r));
  const regionLinks = [`<a href="${pre}${listPath(category)}"${region ? "" : ` class="on"`}>${esc(WEB_TEXT[lang].allSeoul)}</a>`]
    .concat(regions.map((r) => `<a href="${pre}${listPath(category, r)}"${r === region ? ` class="on"` : ""}>${esc(regionName(r, lang) ?? r)}</a>`))
    .join("");
  return `<nav class="nav">${cats}</nav><nav class="nav">${regionLinks}</nav>`;
}

/** 종류(·지역) 목록 페이지 */
export function renderListPage(all: ListItem[], category: Category, region: string | undefined, today: string, lang: WebLang = "ko"): string {
  const t = WEB_TEXT[lang];
  const pre = langPrefix(lang);
  const place = region ? (regionName(region, lang) ?? region) : t.seoul;
  const keyword = CATEGORY_KEYWORD_I18N[lang][category];
  const items = all.filter((i) => i.category === category && (!region || i.region === region));
  const { ongoing, soon } = splitByStatus(items, today);
  const path = listPath(category, region);
  const url = `${SITE.origin}${pre}${path}`;
  const ym = t.yearMonth(Number(today.slice(0, 4)), Number(today.slice(5, 7)));
  const title = t.listTitle(place, keyword, ym);
  const description = items.length > 0 ? t.listDescription(place, keyword, ongoing.length, soon.length) : t.listEmptyDescription(place, keyword);
  const head = [
    metaTags({ title, description, url, path, index: items.length > 0, lang }),
    items.length > 0 ? itemListLd(t.listH1(place, keyword), url, [...ongoing, ...soon], lang) : "",
    `<script type="application/ld+json">${jsonLd({
      "@context": "https://schema.org",
      "@type": "BreadcrumbList",
      itemListElement: [
        { "@type": "ListItem", position: 1, name: t.appName, item: `${SITE.origin}${pre}/` },
        { "@type": "ListItem", position: 2, name: t.listH1(t.seoul, keyword), item: `${SITE.origin}${pre}/${category}` },
        ...(region ? [{ "@type": "ListItem", position: 3, name: t.listH1(place, keyword), item: url }] : []),
      ],
    })}</script>`,
  ].filter(Boolean).join("\n");

  const body = `<div class="body">
${navHtml(all, category, region, lang)}
<h1>${esc(t.listH1(place, keyword))}</h1>
<p class="lead">${esc(t.listLead(monthDay(today, lang), ongoing.length, soon.length))}</p>
${items.length === 0 ? `<p class="notice">${esc(t.listEmptyNotice(place, keyword))}</p>` : ""}
${listSection(t.sectionOngoing, ongoing, today, lang)}
${listSection(t.sectionSoon, soon, today, lang)}
${appPitch(lang)}
</div>`;
  return shell({ title, head, body, lang });
}

/** 첫 화면: 종류마다 곧 끝나는 곳 6개 + 지역 바로가기 */
export function renderHome(all: ListItem[], today: string, lang: WebLang = "ko"): string {
  const t = WEB_TEXT[lang];
  const pre = langPrefix(lang);
  const url = `${SITE.origin}${pre}/`;
  const sections = CATEGORIES.map((c) => {
    const { ongoing, soon } = splitByStatus(all.filter((i) => i.category === c), today);
    const pick = [...ongoing, ...soon].slice(0, 6);
    if (pick.length === 0) return "";
    const keyword = CATEGORY_KEYWORD_I18N[lang][c];
    const regions = REGIONS.filter((r) => all.some((i) => i.category === c && i.region === r));
    return `<h2>${esc(t.homeSection(keyword))}</h2>
<ul class="list">${pick.map((i) => itemHtml(i, today, lang)).join("")}</ul>
<nav class="nav">${regions.map((r) => `<a href="${pre}${listPath(c, r)}">${esc(t.regionCategory(regionName(r, lang) ?? r, categoryName(c, lang)))}</a>`).join("")}</nav>
<a class="more" href="${pre}${listPath(c)}">${esc(t.seeAll(keyword))}</a>`;
  }).join("\n");
  const head = [
    metaTags({ title: t.homeTitle, description: t.homeDescription, url, path: "/", index: true, lang }),
    // 검색엔진 소유 확인은 한국어 첫 화면에만
    lang === "ko" && SITE.verification.google ? `<meta name="google-site-verification" content="${esc(SITE.verification.google)}">` : "",
    lang === "ko" && SITE.verification.naver ? `<meta name="naver-site-verification" content="${esc(SITE.verification.naver)}">` : "",
    `<script type="application/ld+json">${jsonLd({
      "@context": "https://schema.org",
      "@type": "WebSite",
      name: t.appName,
      url,
      inLanguage: HTML_LANG[lang],
      description: t.homeDescription,
    })}</script>`,
  ].filter(Boolean).join("\n");
  const body = `<div class="body">
<h1>${esc(t.homeH1)}</h1>
<p class="lead">${esc(t.homeLead(monthDay(today, lang)))}</p>
<div class="cta" style="margin:16px 0 8px">${storeButtons("web", lang)}</div>
${sections}
</div>`;
  return shell({ title: t.homeTitle, head, body, lang });
}

/** 사이트맵: 첫 화면, 행사가 있는 목록, 지금·곧 열리는 행사 — 언어마다 (한국어 주소 먼저) */
export function renderSitemap(all: ListItem[], today: string): string {
  const paths: { path: string; freq: string; priority: string }[] = [{ path: "/", freq: "daily", priority: "1.0" }];
  for (const c of CATEGORIES) {
    if (!all.some((i) => i.category === c)) continue;
    paths.push({ path: `/${c}`, freq: "daily", priority: "0.9" });
    for (const r of REGIONS) {
      if (all.some((i) => i.category === c && i.region === r)) paths.push({ path: `/${c}/${r}`, freq: "daily", priority: "0.8" });
    }
  }
  for (const i of all) paths.push({ path: `/e/${encodeURIComponent(i.id)}`, freq: "weekly", priority: "0.6" });
  const x = (s: string) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
  const urls = WEB_LANGS.flatMap((lang) =>
    paths.map((p) => ({
      ...p,
      loc: `${SITE.origin}${langPrefix(lang)}${lang !== "ko" && p.path === "/" ? "" : p.path}`,
      priority: lang === "ko" ? p.priority : (Number(p.priority) - 0.1).toFixed(1),
    })),
  );
  return `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${urls.map((u) => `<url><loc>${x(u.loc)}</loc><lastmod>${today}</lastmod><changefreq>${u.freq}</changefreq><priority>${u.priority}</priority></url>`).join("\n")}
</urlset>`;
}

/** PC에서 /app 을 열었을 때: 두 스토어 버튼 */
export function renderAppPage(from?: string, lang: WebLang = "ko"): string {
  const t = WEB_TEXT[lang];
  return shell({
    title: `${t.appPageTitle} | ${t.appName}`,
    head: `<meta name="robots" content="noindex">
<meta name="description" content="${esc(t.homeDescription)}">`,
    body: `<div class="body" style="text-align:center">
<img src="/brand/app-icon.png" width="112" height="112" alt="${esc(t.appName)}" style="border-radius:26px;margin:24px 0 8px">
<h1>${esc(t.appPageTitle)}</h1>
<p class="lead">${esc(t.appPageLead)}</p>
<div class="cta" style="margin-top:20px">${bothStoreButtons(from, lang)}</div>
</div>`,
    lang,
  });
}

/** 주소(언어 앞부분을 뗀 나머지) → 화면 종류 (없으면 null = 404) */
export function route(
  path: string,
): { kind: "home" } | { kind: "sitemap" } | { kind: "app" } | { kind: "list"; category: Category; region?: string } | null {
  const p = path.replace(/\/+$/, "") || "/";
  if (p === "/") return { kind: "home" };
  if (p === "/app") return { kind: "app" };
  if (p === "/sitemap.xml") return { kind: "sitemap" };
  const m = p.match(/^\/(popup|exhibition|fair)(?:\/([a-z]+))?$/);
  if (!m) return null;
  if (m[2] && !REGION_NAMES[m[2]]) return null;
  return { kind: "list", category: m[1] as Category, region: m[2] };
}

async function loadItems(today: string): Promise<ListItem[]> {
  const ym = today.slice(0, 7);
  const db = getFirestore();
  const snaps = await db.getAll(db.doc(`calendars/${ym}`), db.doc(`calendars/${nextMonth(ym)}`));
  const items = snaps.flatMap((s) => (s.get("items") as ListItem[] | undefined) ?? []);
  return upcomingItems(items, today);
}

export const ssrList = onRequest({ memory: "256MiB", concurrency: 40 }, async (req, res) => {
  if (req.method !== "GET" && req.method !== "HEAD") {
    res.status(405).send("");
    return;
  }
  const { lang, rest } = splitLang(req.path);
  const r = route(rest);
  if (!r) {
    res.set("Content-Type", "text/html; charset=utf-8");
    res.set("Cache-Control", "public, max-age=60, s-maxage=300");
    res.status(404).send(renderNotFound(lang));
    return;
  }
  if (r.kind === "app") {
    // 기기마다 갈 곳이 달라 CDN에 캐시하지 않음
    const from = typeof req.query.from === "string" ? req.query.from : undefined;
    res.set("Cache-Control", "private, no-store");
    res.set("Vary", "User-Agent");
    const to = storeRedirect(req.get("user-agent"), from);
    if (to) {
      res.redirect(302, to);
      return;
    }
    res.set("Content-Type", "text/html; charset=utf-8");
    res.status(200).send(renderAppPage(from, lang));
    return;
  }
  try {
    const today = seoulToday();
    const all = await loadItems(today);
    res.set("Cache-Control", "public, max-age=300, s-maxage=3600");
    if (r.kind === "sitemap") {
      res.set("Content-Type", "application/xml; charset=utf-8");
      res.status(200).send(renderSitemap(all, today));
      return;
    }
    res.set("Content-Type", "text/html; charset=utf-8");
    res.status(200).send(r.kind === "home" ? renderHome(all, today, lang) : renderListPage(all, r.category, r.region, today, lang));
  } catch (err) {
    logger.error("목록 페이지 만들기 실패", { path: req.path, err: String(err) });
    res.set("Cache-Control", "no-store");
    res.status(500).send(renderNotFound(lang));
  }
});
