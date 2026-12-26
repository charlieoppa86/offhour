/**
 * 공유 사이트 다국어 (다국어 4단계, 2026-12-18). 한국어는 지금 주소 그대로, 다른 언어는 주소 앞에 /en·/ja·/zh-hans·/zh-hant.
 * 행사 제목·운영 시간은 행사 문서의 i18n(기계 번역 + 관리자 검수)을 쓰고, 화면 문구는 이 파일의 사전을 씁니다.
 * 앱 문구(lib/l10n)와 같은 뜻으로 맞춥니다.
 */

export const WEB_LANGS = ["ko", "en", "ja", "zh-hans", "zh-hant"] as const;
export type WebLang = (typeof WEB_LANGS)[number];

/** 행사 i18n 키 (앱 언어 이름과 같음). 한국어는 원문 */
export const I18N_KEY: Record<WebLang, "en" | "ja" | "zh" | "zh_Hant" | null> = {
  ko: null,
  en: "en",
  ja: "ja",
  "zh-hans": "zh",
  "zh-hant": "zh_Hant",
};
export const HTML_LANG: Record<WebLang, string> = { ko: "ko", en: "en", ja: "ja", "zh-hans": "zh-Hans", "zh-hant": "zh-Hant" };
export const OG_LOCALE: Record<WebLang, string> = { ko: "ko_KR", en: "en_US", ja: "ja_JP", "zh-hans": "zh_CN", "zh-hant": "zh_TW" };

/** 주소 앞부분: 한국어 "" / 영어 "/en" */
export const langPrefix = (lang: WebLang) => (lang === "ko" ? "" : `/${lang}`);

/** "/en/popup/seongsu" → { lang: "en", rest: "/popup/seongsu" }. 언어가 없으면 한국어 */
export function splitLang(path: string): { lang: WebLang; rest: string } {
  const m = path.match(/^\/(en|ja|zh-hans|zh-hant)(\/.*)?$/);
  if (!m) return { lang: "ko", rest: path || "/" };
  return { lang: m[1] as WebLang, rest: m[2] || "/" };
}

/** 앱 언어 이름(lib/l10n localeName) → 웹 언어 */
export const WEB_LANG_OF_APP: Record<string, WebLang> = { ko: "ko", en: "en", ja: "ja", zh: "zh-hans", zh_Hant: "zh-hant" };

type Category = "popup" | "exhibition" | "fair";

export const CATEGORY_I18N: Record<WebLang, Record<Category, string>> = {
  ko: { popup: "팝업", exhibition: "전시", fair: "박람회" },
  en: { popup: "Pop-up", exhibition: "Exhibition", fair: "Fair" },
  ja: { popup: "ポップアップ", exhibition: "展示", fair: "見本市" },
  "zh-hans": { popup: "快闪店", exhibition: "展览", fair: "博览会" },
  "zh-hant": { popup: "快閃店", exhibition: "展覽", fair: "博覽會" },
};

/** 검색어에 맞춘 종류 이름 (목록 페이지 제목) */
export const CATEGORY_KEYWORD_I18N: Record<WebLang, Record<Category, string>> = {
  ko: { popup: "팝업스토어", exhibition: "전시회", fair: "박람회" },
  en: { popup: "Pop-up Stores", exhibition: "Exhibitions", fair: "Fairs" },
  ja: { popup: "ポップアップストア", exhibition: "展示会", fair: "見本市" },
  "zh-hans": { popup: "快闪店", exhibition: "展览", fair: "博览会" },
  "zh-hant": { popup: "快閃店", exhibition: "展覽", fair: "博覽會" },
};

export const REGION_I18N: Record<WebLang, Record<string, string>> = {
  ko: {
    seongsu: "성수", yongsan: "용산", hongdae: "홍대", hapjeong: "합정", yeouido: "여의도", songpa: "송파", jongno: "종로",
    euljiro: "을지로", apgujeong: "압구정", sinsa: "신사", samseong: "삼성", gangnam: "강남",
  },
  en: {
    seongsu: "Seongsu", yongsan: "Yongsan", hongdae: "Hongdae", hapjeong: "Hapjeong", yeouido: "Yeouido", songpa: "Songpa", jongno: "Jongno",
    euljiro: "Euljiro", apgujeong: "Apgujeong", sinsa: "Sinsa", samseong: "Samseong", gangnam: "Gangnam",
  },
  ja: {
    seongsu: "ソンス", yongsan: "ヨンサン", hongdae: "ホンデ", hapjeong: "ハプチョン", yeouido: "ヨイド", songpa: "ソンパ", jongno: "チョンノ",
    euljiro: "ウルチロ", apgujeong: "アックジョン", sinsa: "シンサ", samseong: "サムソン", gangnam: "カンナム",
  },
  "zh-hans": {
    seongsu: "圣水", yongsan: "龙山", hongdae: "弘大", hapjeong: "合井", yeouido: "汝矣岛", songpa: "松坡", jongno: "钟路",
    euljiro: "乙支路", apgujeong: "狎鸥亭", sinsa: "新沙", samseong: "三成", gangnam: "江南",
  },
  "zh-hant": {
    seongsu: "聖水", yongsan: "龍山", hongdae: "弘大", hapjeong: "合井", yeouido: "汝矣島", songpa: "松坡", jongno: "鍾路",
    euljiro: "乙支路", apgujeong: "狎鷗亭", sinsa: "新沙", samseong: "三成", gangnam: "江南",
  },
};

/** 화면 문구 */
export type WebText = {
  appName: string;
  seoul: string;
  allSeoul: string;
  period: string;
  place: string;
  hours: string;
  hoursUnknown: string;
  source: string;
  officialPage: string;
  naverMap: string;
  kakaoMap: string;
  googleMap: string;
  endedNotice: string;
  relatedHeading: (region: string | undefined) => string;
  notFoundTitle: string;
  notFoundBody: string;
  getApp: string;
  appStore: string;
  googlePlay: string;
  footer: string;
  dataSources: string;
  terms: string;
  privacy: string;
  badgeEnded: string;
  badgeEndsToday: string;
  badgeStarts: (md: string) => string;
  imageAlt: (title: string) => string;
  /** "12월 18일" */
  monthDay: (month: number, day: number) => string;
  /** "2026년 12월" */
  yearMonth: (year: number, month: number) => string;
  listTitle: (place: string, keyword: string, ym: string) => string;
  listDescription: (place: string, keyword: string, ongoing: number, soon: number) => string;
  listEmptyDescription: (place: string, keyword: string) => string;
  listH1: (place: string, keyword: string) => string;
  listLead: (date: string, ongoing: number, soon: number) => string;
  listEmptyNotice: (place: string, keyword: string) => string;
  sectionOngoing: string;
  sectionSoon: string;
  appPitch: string;
  homeTitle: string;
  homeDescription: string;
  homeH1: string;
  homeLead: (date: string) => string;
  homeSection: (keyword: string) => string;
  seeAll: (keyword: string) => string;
  regionCategory: (region: string, category: string) => string;
  appPageTitle: string;
  appPageLead: string;
};

export const WEB_TEXT: Record<WebLang, WebText> = {
  ko: {
    appName: "오프아워",
    seoul: "서울",
    allSeoul: "서울 전체",
    period: "기간",
    place: "장소",
    hours: "운영 시간",
    hoursUnknown: "공식 채널에서 확인해 주세요",
    source: "정보 출처",
    officialPage: "공식 페이지 열기 ↗",
    naverMap: "네이버 지도",
    kakaoMap: "카카오맵",
    googleMap: "Google 지도",
    endedNotice: "끝난 행사예요. 오프아워 앱에서 지금 열리는 전시·팝업을 찾아보세요.",
    relatedHeading: (r) => `${r ?? "같은 지역"}에서 지금 열리는 행사`,
    notFoundTitle: "찾을 수 없는 행사예요",
    notFoundBody: "행사가 내려갔거나 주소가 바뀌었을 수 있어요.",
    getApp: "오프아워 앱 받기",
    appStore: "App Store에서 받기",
    googlePlay: "Google Play에서 받기",
    footer: "행사 정보는 공식 채널과 공공데이터를 바탕으로 정리했어요. 방문 전 공식 채널에서 한 번 더 확인해 주세요.",
    dataSources: "데이터 출처",
    terms: "이용약관",
    privacy: "개인정보 처리방침",
    badgeEnded: "끝난 행사",
    badgeEndsToday: "오늘 마감",
    badgeStarts: (md) => `${md} 시작`,
    imageAlt: (t) => `${t} 대표 이미지`,
    monthDay: (m, d) => `${m}월 ${d}일`,
    yearMonth: (y, m) => `${y}년 ${m}월`,
    listTitle: (p, k, ym) => `${p} ${k} 일정 · 지금 열린 곳 (${ym}) | 오프아워`,
    listDescription: (p, k, o, s) =>
      `${p}에서 지금 열린 ${k} ${o}곳${s ? `, 곧 열릴 ${s}곳` : ""}. 기간·장소·운영 시간을 한눈에 보고 끝나기 전에 알림 받으세요.`,
    listEmptyDescription: (p, k) => `${p} ${k} 일정을 모아 보여 드려요. 지금은 열린 곳이 없어요.`,
    listH1: (p, k) => `${p} ${k} 일정`,
    listLead: (d, o, s) => `${d} 기준 지금 열린 곳 ${o}곳${s ? ` · 곧 열릴 곳 ${s}곳` : ""}`,
    listEmptyNotice: (p, k) => `지금은 ${p}에 열린 ${k}가 없어요. 다른 지역도 둘러보세요.`,
    sectionOngoing: "지금 열린 곳 · 끝나는 날 빠른 순",
    sectionSoon: "곧 열릴 곳",
    appPitch: "오프아워 앱에서 찜하면 끝나기 3일 전에 알려드려요.",
    homeTitle: "오프아워 · 서울 팝업스토어·전시회·박람회 일정 캘린더",
    homeDescription: "성수·용산·홍대 등 서울의 팝업스토어, 전시회, 박람회를 지역별로 한눈에. 찜하면 끝나기 3일 전에 알려드려요.",
    homeH1: "서울 팝업·전시·박람회, 놓치기 전에",
    homeLead: (d) => `${d} 기준 지금 열린 곳과 곧 열릴 곳을 지역별로 모았어요.`,
    homeSection: (k) => `서울 ${k} · 곧 끝나는 곳`,
    seeAll: (k) => `서울 ${k} 전체 보기 →`,
    regionCategory: (r, c) => `${r} ${c}`,
    appPageTitle: "오프아워 앱 받기",
    appPageLead: "서울 팝업·전시·박람회, 놓치기 전에. 휴대폰 카메라로 이 페이지를 열면 맞는 스토어로 바로 가요.",
  },
  en: {
    appName: "OFFHOUR",
    seoul: "Seoul",
    allSeoul: "All of Seoul",
    period: "Dates",
    place: "Location",
    hours: "Hours",
    hoursUnknown: "Check the official channel",
    source: "Source",
    officialPage: "Official page ↗",
    naverMap: "Naver Map",
    kakaoMap: "KakaoMap",
    googleMap: "Google Maps",
    endedNotice: "This event has ended. Find what's on now in the OFFHOUR app.",
    relatedHeading: (r) => `On now in ${r ?? "the same area"}`,
    notFoundTitle: "Event not found",
    notFoundBody: "It may have been removed or the link has changed.",
    getApp: "Get the OFFHOUR app",
    appStore: "Download on the App Store",
    googlePlay: "Get it on Google Play",
    footer:
      "Event info is compiled from official channels and public data, and titles are machine-translated. Please check the official channel before you go.",
    dataSources: "Data sources",
    terms: "Terms",
    privacy: "Privacy",
    badgeEnded: "Ended",
    badgeEndsToday: "Ends today",
    badgeStarts: (md) => `Starts ${md}`,
    imageAlt: (t) => `${t} main image`,
    monthDay: (m, d) => `${["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][m - 1]} ${d}`,
    yearMonth: (y, m) =>
      `${["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][m - 1]} ${y}`,
    listTitle: (p, k, ym) => `${p} ${k} · What's on now (${ym}) | OFFHOUR`,
    listDescription: (p, k, o, s) =>
      `${o} ${k.toLowerCase()} open now in ${p}${s ? ` and ${s} opening soon` : ""}. See dates, locations and hours at a glance, and get reminded before they end.`,
    listEmptyDescription: (p, k) => `${k} in ${p}. Nothing is open right now.`,
    listH1: (p, k) => `${p} ${k}`,
    listLead: (d, o, s) => `As of ${d}: ${o} open now${s ? ` · ${s} opening soon` : ""}`,
    listEmptyNotice: (p, k) => `No ${k.toLowerCase()} open in ${p} right now. Try another area.`,
    sectionOngoing: "Open now · ending soonest first",
    sectionSoon: "Opening soon",
    appPitch: "Save events in the OFFHOUR app and we'll remind you 3 days before they end.",
    homeTitle: "OFFHOUR · Seoul pop-up stores, exhibitions & fairs calendar",
    homeDescription:
      "Pop-up stores, exhibitions and fairs in Seoul by area — Seongsu, Yongsan, Hongdae and more. Save one and we'll remind you before it ends.",
    homeH1: "Seoul pop-ups, exhibitions & fairs — before they're gone",
    homeLead: (d) => `What's open now and opening soon, by area (as of ${d}).`,
    homeSection: (k) => `Seoul ${k} · ending soon`,
    seeAll: (k) => `All Seoul ${k} →`,
    regionCategory: (r, c) => `${r} ${c}`,
    appPageTitle: "Get the OFFHOUR app",
    appPageLead: "Seoul pop-ups, exhibitions and fairs — before they're gone. Open this page on your phone to go straight to your app store.",
  },
  ja: {
    appName: "OFFHOUR",
    seoul: "ソウル",
    allSeoul: "ソウル全体",
    period: "期間",
    place: "場所",
    hours: "営業時間",
    hoursUnknown: "公式チャンネルでご確認ください",
    source: "情報元",
    officialPage: "公式ページを開く ↗",
    naverMap: "NAVER地図",
    kakaoMap: "カカオマップ",
    googleMap: "Googleマップ",
    endedNotice: "終了したイベントです。OFFHOURアプリで開催中の展示・ポップアップを探してみてください。",
    relatedHeading: (r) => `${r ?? "同じエリア"}で開催中のイベント`,
    notFoundTitle: "イベントが見つかりません",
    notFoundBody: "イベントが削除されたか、URLが変わった可能性があります。",
    getApp: "OFFHOURアプリを入手",
    appStore: "App Storeで入手",
    googlePlay: "Google Playで入手",
    footer: "イベント情報は公式チャンネルと公共データをもとにまとめ、タイトルは機械翻訳です。お出かけ前に公式チャンネルでご確認ください。",
    dataSources: "データ出典",
    terms: "利用規約",
    privacy: "プライバシーポリシー",
    badgeEnded: "終了",
    badgeEndsToday: "本日終了",
    badgeStarts: (md) => `${md} 開始`,
    imageAlt: (t) => `${t} メイン画像`,
    monthDay: (m, d) => `${m}月${d}日`,
    yearMonth: (y, m) => `${y}年${m}月`,
    listTitle: (p, k, ym) => `${p}の${k} · 開催中(${ym}) | OFFHOUR`,
    listDescription: (p, k, o, s) =>
      `${p}で開催中の${k}${o}件${s ? `、まもなく開催${s}件` : ""}。期間・場所・営業時間をひと目で確認、終了前にお知らせします。`,
    listEmptyDescription: (p, k) => `${p}の${k}スケジュールです。現在開催中のものはありません。`,
    listH1: (p, k) => `${p}の${k}`,
    listLead: (d, o, s) => `${d}時点で開催中${o}件${s ? ` · まもなく開催${s}件` : ""}`,
    listEmptyNotice: (p, k) => `現在${p}で開催中の${k}はありません。ほかのエリアもご覧ください。`,
    sectionOngoing: "開催中 · 終了が近い順",
    sectionSoon: "まもなく開催",
    appPitch: "OFFHOURアプリでお気に入りに追加すると、終了3日前にお知らせします。",
    homeTitle: "OFFHOUR · ソウルのポップアップストア・展示会・見本市カレンダー",
    homeDescription: "ソンス・ヨンサン・ホンデなどソウルのポップアップストア、展示会、見本市をエリア別にひと目で。お気に入りに追加すると終了前にお知らせします。",
    homeH1: "ソウルのポップアップ・展示・見本市を見逃さない",
    homeLead: (d) => `${d}時点で開催中・まもなく開催のイベントをエリア別にまとめました。`,
    homeSection: (k) => `ソウルの${k} · まもなく終了`,
    seeAll: (k) => `ソウルの${k}をすべて見る →`,
    regionCategory: (r, c) => `${r}の${c}`,
    appPageTitle: "OFFHOURアプリを入手",
    appPageLead: "ソウルのポップアップ・展示・見本市を見逃さない。スマートフォンでこのページを開くと、対応するストアに移動します。",
  },
  "zh-hans": {
    appName: "OFFHOUR",
    seoul: "首尔",
    allSeoul: "首尔全部",
    period: "日期",
    place: "地点",
    hours: "营业时间",
    hoursUnknown: "请查看官方渠道",
    source: "信息来源",
    officialPage: "打开官方页面 ↗",
    naverMap: "Naver地图",
    kakaoMap: "Kakao地图",
    googleMap: "Google地图",
    endedNotice: "该活动已结束。在OFFHOUR应用中查找正在进行的展览和快闪店吧。",
    relatedHeading: (r) => `${r ?? "同一地区"}正在进行的活动`,
    notFoundTitle: "找不到该活动",
    notFoundBody: "活动可能已下架，或链接已更改。",
    getApp: "下载OFFHOUR应用",
    appStore: "在App Store下载",
    googlePlay: "在Google Play下载",
    footer: "活动信息根据官方渠道和公共数据整理，标题为机器翻译。出发前请在官方渠道再次确认。",
    dataSources: "数据来源",
    terms: "服务条款",
    privacy: "隐私政策",
    badgeEnded: "已结束",
    badgeEndsToday: "今天结束",
    badgeStarts: (md) => `${md} 开始`,
    imageAlt: (t) => `${t} 主图`,
    monthDay: (m, d) => `${m}月${d}日`,
    yearMonth: (y, m) => `${y}年${m}月`,
    listTitle: (p, k, ym) => `${p}${k} · 正在进行(${ym}) | OFFHOUR`,
    listDescription: (p, k, o, s) =>
      `${p}正在进行的${k}${o}处${s ? `，即将开始${s}处` : ""}。日期、地点、营业时间一目了然，结束前提醒你。`,
    listEmptyDescription: (p, k) => `${p}${k}日程。目前没有正在进行的活动。`,
    listH1: (p, k) => `${p}${k}`,
    listLead: (d, o, s) => `截至${d}，正在进行${o}处${s ? ` · 即将开始${s}处` : ""}`,
    listEmptyNotice: (p, k) => `目前${p}没有正在进行的${k}。看看其他地区吧。`,
    sectionOngoing: "正在进行 · 按结束日期排序",
    sectionSoon: "即将开始",
    appPitch: "在OFFHOUR应用中收藏，结束前3天提醒你。",
    homeTitle: "OFFHOUR · 首尔快闪店、展览、博览会日历",
    homeDescription: "按地区一览首尔圣水、龙山、弘大等地的快闪店、展览和博览会。收藏后会在结束前提醒你。",
    homeH1: "首尔快闪店、展览、博览会，别错过",
    homeLead: (d) => `按地区整理了截至${d}正在进行和即将开始的活动。`,
    homeSection: (k) => `首尔${k} · 即将结束`,
    seeAll: (k) => `查看首尔全部${k} →`,
    regionCategory: (r, c) => `${r}${c}`,
    appPageTitle: "下载OFFHOUR应用",
    appPageLead: "首尔快闪店、展览、博览会，别错过。用手机打开此页面即可直接前往应用商店。",
  },
  "zh-hant": {
    appName: "OFFHOUR",
    seoul: "首爾",
    allSeoul: "首爾全部",
    period: "日期",
    place: "地點",
    hours: "營業時間",
    hoursUnknown: "請查看官方管道",
    source: "資訊來源",
    officialPage: "開啟官方頁面 ↗",
    naverMap: "Naver地圖",
    kakaoMap: "Kakao地圖",
    googleMap: "Google地圖",
    endedNotice: "該活動已結束。在OFFHOUR應用程式中尋找正在進行的展覽和快閃店吧。",
    relatedHeading: (r) => `${r ?? "同一地區"}正在進行的活動`,
    notFoundTitle: "找不到該活動",
    notFoundBody: "活動可能已下架，或連結已變更。",
    getApp: "下載OFFHOUR應用程式",
    appStore: "在App Store下載",
    googlePlay: "在Google Play下載",
    footer: "活動資訊根據官方管道和公共資料整理，標題為機器翻譯。出發前請在官方管道再次確認。",
    dataSources: "資料來源",
    terms: "服務條款",
    privacy: "隱私權政策",
    badgeEnded: "已結束",
    badgeEndsToday: "今天結束",
    badgeStarts: (md) => `${md} 開始`,
    imageAlt: (t) => `${t} 主圖`,
    monthDay: (m, d) => `${m}月${d}日`,
    yearMonth: (y, m) => `${y}年${m}月`,
    listTitle: (p, k, ym) => `${p}${k} · 正在進行(${ym}) | OFFHOUR`,
    listDescription: (p, k, o, s) =>
      `${p}正在進行的${k}${o}處${s ? `，即將開始${s}處` : ""}。日期、地點、營業時間一目了然，結束前提醒你。`,
    listEmptyDescription: (p, k) => `${p}${k}日程。目前沒有正在進行的活動。`,
    listH1: (p, k) => `${p}${k}`,
    listLead: (d, o, s) => `截至${d}，正在進行${o}處${s ? ` · 即將開始${s}處` : ""}`,
    listEmptyNotice: (p, k) => `目前${p}沒有正在進行的${k}。看看其他地區吧。`,
    sectionOngoing: "正在進行 · 依結束日期排序",
    sectionSoon: "即將開始",
    appPitch: "在OFFHOUR應用程式中收藏，結束前3天提醒你。",
    homeTitle: "OFFHOUR · 首爾快閃店、展覽、博覽會日曆",
    homeDescription: "依地區一覽首爾聖水、龍山、弘大等地的快閃店、展覽和博覽會。收藏後會在結束前提醒你。",
    homeH1: "首爾快閃店、展覽、博覽會，別錯過",
    homeLead: (d) => `依地區整理了截至${d}正在進行和即將開始的活動。`,
    homeSection: (k) => `首爾${k} · 即將結束`,
    seeAll: (k) => `查看首爾全部${k} →`,
    regionCategory: (r, c) => `${r}${c}`,
    appPageTitle: "下載OFFHOUR應用程式",
    appPageLead: "首爾快閃店、展覽、博覽會，別錯過。用手機開啟此頁面即可直接前往應用程式商店。",
  },
};

/** 언어별 같은 페이지 주소 (hreflang). x-default는 한국어 */
export function alternateLinks(origin: string, rest: string): string {
  const path = rest === "/" ? "/" : rest;
  return [
    ...WEB_LANGS.map(
      (l) => `<link rel="alternate" hreflang="${HTML_LANG[l]}" href="${origin}${langPrefix(l)}${l === "ko" ? path : path === "/" ? "" : path}">`,
    ),
    `<link rel="alternate" hreflang="x-default" href="${origin}${path}">`,
  ].join("\n");
}
