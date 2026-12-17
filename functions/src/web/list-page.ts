import { getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { onRequest } from "firebase-functions/https";
import { seoulToday } from "../jobs/seoul-events";
import {
  badge,
  bothStoreButtons,
  CATEGORY_NAMES,
  esc,
  jsonLd,
  period,
  REGION_NAMES,
  renderNotFound,
  safeUrl,
  shell,
  SITE,
  storeButtons,
  storeRedirect,
  type ShareEvent,
} from "./share-page";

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
 * 데이터는 앱 홈과 같은 월 묶음(calendars/{이번 달}, {다음 달}) 2개만 읽고, CDN이 1시간 캐시합니다.
 * 행사가 없는 목록은 얇은 페이지라 검색에서 빼도록 noindex.
 */

type Category = ShareEvent["category"];
export type ListItem = Pick<ShareEvent, "id" | "title" | "category" | "region" | "startDate" | "endDate" | "imageUrl">;

export const CATEGORIES: Category[] = ["popup", "exhibition", "fair"];
/** 검색어에 맞춘 종류 이름 (페이지 제목·제목줄) */
export const CATEGORY_KEYWORDS: Record<Category, string> = { popup: "팝업스토어", exhibition: "전시회", fair: "박람회" };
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

const monthDay = (ymd: string) => `${Number(ymd.slice(5, 7))}월 ${Number(ymd.slice(8, 10))}일`;
const listPath = (c: Category, region?: string) => (region ? `/${c}/${region}` : `/${c}`);

function itemHtml(i: ListItem, today: string): string {
  const img = safeUrl(i.imageUrl, true);
  const region = REGION_NAMES[i.region];
  const meta = [CATEGORY_NAMES[i.category], region, period(i.startDate, i.endDate)].filter(Boolean).join(" · ");
  return `<li><a href="/e/${encodeURIComponent(i.id)}">${img ? `<img src="${esc(img)}" width="56" height="70" alt="" loading="lazy">` : `<span class="noimg"></span>`}<span><b>${esc(i.title)}</b><small>${esc(meta)} · <span class="d">${esc(badge(i, today))}</span></small></span></a></li>`;
}

function listSection(title: string, items: ListItem[], today: string): string {
  if (items.length === 0) return "";
  return `<h2>${esc(title)}</h2><ul class="list">${items.map((i) => itemHtml(i, today)).join("")}</ul>`;
}

function itemListLd(name: string, url: string, items: ListItem[]): string {
  return `<script type="application/ld+json">${jsonLd({
    "@context": "https://schema.org",
    "@type": "ItemList",
    name,
    url,
    numberOfItems: items.length,
    itemListElement: items.slice(0, 50).map((i, n) => ({
      "@type": "ListItem",
      position: n + 1,
      url: `${SITE.origin}/e/${encodeURIComponent(i.id)}`,
      name: i.title,
    })),
  })}</script>`;
}

function metaTags(opts: { title: string; description: string; url: string; index: boolean }): string {
  return [
    `<meta name="description" content="${esc(opts.description)}">`,
    `<link rel="canonical" href="${esc(opts.url)}">`,
    opts.index ? "" : `<meta name="robots" content="noindex">`,
    `<meta property="og:type" content="website">`,
    `<meta property="og:site_name" content="오프아워">`,
    `<meta property="og:locale" content="ko_KR">`,
    `<meta property="og:url" content="${esc(opts.url)}">`,
    `<meta property="og:title" content="${esc(opts.title)}">`,
    `<meta property="og:description" content="${esc(opts.description)}">`,
    `<meta property="og:image" content="${SITE.origin}/brand/app-icon.png">`,
    SITE.appStoreId ? `<meta name="apple-itunes-app" content="app-id=${esc(SITE.appStoreId)}">` : "",
  ].filter(Boolean).join("\n");
}

const appPitch = `<p class="lead" style="margin-top:8px">오프아워 앱에서 찜하면 끝나기 3일 전에 알려드려요.</p><div class="cta">${storeButtons()}</div>`;

/** 종류 탭 + 그 종류에 행사가 있는 지역 바로가기 */
function navHtml(all: ListItem[], category: Category, region?: string): string {
  const cats = CATEGORIES.map(
    (c) => `<a href="${listPath(c, region && all.some((i) => i.category === c && i.region === region) ? region : undefined)}"${c === category ? ` class="on"` : ""}>${CATEGORY_NAMES[c]}</a>`,
  ).join("");
  const regions = REGIONS.filter((r) => all.some((i) => i.category === category && i.region === r));
  const regionLinks = [`<a href="${listPath(category)}"${region ? "" : ` class="on"`}>서울 전체</a>`]
    .concat(regions.map((r) => `<a href="${listPath(category, r)}"${r === region ? ` class="on"` : ""}>${esc(REGION_NAMES[r])}</a>`))
    .join("");
  return `<nav class="nav">${cats}</nav><nav class="nav">${regionLinks}</nav>`;
}

/** 종류(·지역) 목록 페이지 */
export function renderListPage(all: ListItem[], category: Category, region: string | undefined, today: string): string {
  const place = region ? REGION_NAMES[region] : "서울";
  const keyword = CATEGORY_KEYWORDS[category];
  const items = all.filter((i) => i.category === category && (!region || i.region === region));
  const { ongoing, soon } = splitByStatus(items, today);
  const url = `${SITE.origin}${listPath(category, region)}`;
  const ym = `${today.slice(0, 4)}년 ${Number(today.slice(5, 7))}월`;
  const title = `${place} ${keyword} 일정 · 지금 열린 곳 (${ym}) | 오프아워`;
  const description =
    items.length > 0
      ? `${place}에서 지금 열린 ${keyword} ${ongoing.length}곳${soon.length ? `, 곧 열릴 ${soon.length}곳` : ""}. 기간·장소·운영 시간을 한눈에 보고 끝나기 전에 알림 받으세요.`
      : `${place} ${keyword} 일정을 모아 보여 드려요. 지금은 열린 곳이 없어요.`;
  const head = [
    metaTags({ title, description, url, index: items.length > 0 }),
    items.length > 0 ? itemListLd(`${place} ${keyword} 일정`, url, [...ongoing, ...soon]) : "",
    `<script type="application/ld+json">${jsonLd({
      "@context": "https://schema.org",
      "@type": "BreadcrumbList",
      itemListElement: [
        { "@type": "ListItem", position: 1, name: "오프아워", item: `${SITE.origin}/` },
        { "@type": "ListItem", position: 2, name: `서울 ${keyword}`, item: `${SITE.origin}/${category}` },
        ...(region ? [{ "@type": "ListItem", position: 3, name: `${place} ${keyword}`, item: url }] : []),
      ],
    })}</script>`,
  ].filter(Boolean).join("\n");

  const body = `<div class="body">
${navHtml(all, category, region)}
<h1>${esc(place)} ${esc(keyword)} 일정</h1>
<p class="lead">${esc(monthDay(today))} 기준 지금 열린 곳 ${ongoing.length}곳${soon.length ? ` · 곧 열릴 곳 ${soon.length}곳` : ""}</p>
${items.length === 0 ? `<p class="notice">지금은 ${esc(place)}에 열린 ${esc(keyword)}가 없어요. 다른 지역도 둘러보세요.</p>` : ""}
${listSection("지금 열린 곳 · 끝나는 날 빠른 순", ongoing, today)}
${listSection("곧 열릴 곳", soon, today)}
${appPitch}
</div>`;
  return shell({ title, head, body });
}

/** 첫 화면: 종류마다 곧 끝나는 곳 6개 + 지역 바로가기 */
export function renderHome(all: ListItem[], today: string): string {
  const title = "오프아워 · 서울 팝업스토어·전시회·박람회 일정 캘린더";
  const description = "성수·용산·홍대 등 서울의 팝업스토어, 전시회, 박람회를 지역별로 한눈에. 찜하면 끝나기 3일 전에 알려드려요.";
  const url = `${SITE.origin}/`;
  const sections = CATEGORIES.map((c) => {
    const { ongoing, soon } = splitByStatus(all.filter((i) => i.category === c), today);
    const pick = [...ongoing, ...soon].slice(0, 6);
    if (pick.length === 0) return "";
    const regions = REGIONS.filter((r) => all.some((i) => i.category === c && i.region === r));
    return `<h2>${esc(`서울 ${CATEGORY_KEYWORDS[c]}`)} · 곧 끝나는 곳</h2>
<ul class="list">${pick.map((i) => itemHtml(i, today)).join("")}</ul>
<nav class="nav">${regions.map((r) => `<a href="${listPath(c, r)}">${esc(`${REGION_NAMES[r]} ${CATEGORY_NAMES[c]}`)}</a>`).join("")}</nav>
<a class="more" href="${listPath(c)}">${esc(`서울 ${CATEGORY_KEYWORDS[c]}`)} 전체 보기 →</a>`;
  }).join("\n");
  const head = [
    metaTags({ title, description, url, index: true }),
    SITE.verification.google ? `<meta name="google-site-verification" content="${esc(SITE.verification.google)}">` : "",
    SITE.verification.naver ? `<meta name="naver-site-verification" content="${esc(SITE.verification.naver)}">` : "",
    `<script type="application/ld+json">${jsonLd({
      "@context": "https://schema.org",
      "@type": "WebSite",
      name: "오프아워",
      url,
      description,
    })}</script>`,
  ].filter(Boolean).join("\n");
  const body = `<div class="body">
<h1>서울 팝업·전시·박람회, 놓치기 전에</h1>
<p class="lead">${esc(monthDay(today))} 기준 지금 열린 곳과 곧 열릴 곳을 지역별로 모았어요.</p>
<div class="cta" style="margin:16px 0 8px">${storeButtons()}</div>
${sections}
</div>`;
  return shell({ title, head, body });
}

/** 사이트맵: 첫 화면, 행사가 있는 목록, 지금·곧 열리는 행사 */
export function renderSitemap(all: ListItem[], today: string): string {
  const urls: { loc: string; freq: string; priority: string }[] = [{ loc: `${SITE.origin}/`, freq: "daily", priority: "1.0" }];
  for (const c of CATEGORIES) {
    if (!all.some((i) => i.category === c)) continue;
    urls.push({ loc: `${SITE.origin}/${c}`, freq: "daily", priority: "0.9" });
    for (const r of REGIONS) {
      if (all.some((i) => i.category === c && i.region === r)) urls.push({ loc: `${SITE.origin}/${c}/${r}`, freq: "daily", priority: "0.8" });
    }
  }
  for (const i of all) urls.push({ loc: `${SITE.origin}/e/${encodeURIComponent(i.id)}`, freq: "weekly", priority: "0.6" });
  const x = (s: string) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
  return `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${urls.map((u) => `<url><loc>${x(u.loc)}</loc><lastmod>${today}</lastmod><changefreq>${u.freq}</changefreq><priority>${u.priority}</priority></url>`).join("\n")}
</urlset>`;
}

/** PC에서 /app 을 열었을 때: 두 스토어 버튼 */
export function renderAppPage(from?: string): string {
  return shell({
    title: "오프아워 앱 받기 | 오프아워",
    head: `<meta name="robots" content="noindex">
<meta name="description" content="서울 팝업스토어·전시회·박람회 일정을 캘린더로. 찜하면 끝나기 3일 전에 알려 드려요.">`,
    body: `<div class="body" style="text-align:center">
<img src="/brand/app-icon.png" width="112" height="112" alt="오프아워" style="border-radius:26px;margin:24px 0 8px">
<h1>오프아워 앱 받기</h1>
<p class="lead">서울 팝업·전시·박람회, 놓치기 전에. 휴대폰 카메라로 이 페이지를 열면 맞는 스토어로 바로 가요.</p>
<div class="cta" style="margin-top:20px">${bothStoreButtons(from)}</div>
</div>`,
  });
}

/** 주소 → 화면 종류 (없으면 null = 404) */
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
  const r = route(req.path);
  if (!r) {
    res.set("Content-Type", "text/html; charset=utf-8");
    res.set("Cache-Control", "public, max-age=60, s-maxage=300");
    res.status(404).send(renderNotFound());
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
    res.status(200).send(renderAppPage(from));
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
    res.status(200).send(r.kind === "home" ? renderHome(all, today) : renderListPage(all, r.category, r.region, today));
  } catch (err) {
    logger.error("목록 페이지 만들기 실패", { path: req.path, err: String(err) });
    res.set("Cache-Control", "no-store");
    res.status(500).send(renderNotFound());
  }
});
