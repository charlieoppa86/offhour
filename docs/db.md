# 오프아워(Offhour) DB 설계

| 항목 | 내용 |
|---|---|
| 문서 버전 | v0.3 (초안) — Vercel 제거, Cloud Functions 기준, 관리자 권한 규칙·광고 관련 휴대폰 저장값, 홈 보기 설정값(LS-12~14) 추가 |
| 작성일 | 2026-12-12 |
| 근거 문서 | [blueprint.md](./blueprint.md), [userstory.md](./userstory.md), [ia.md](./ia.md), [prd.md](./prd.md) |
| 함께 보는 문서 | [api.md](./api.md) (이 DB를 읽고 쓰는 방법) |
| 기술 기반 | **Google Firebase** — Cloud Firestore(DB), Authentication(익명 로그인), Cloud Messaging(푸시), Remote Config, Analytics, Crashlytics / 광고는 Google AdMob |
| 서버 작업 | **Cloud Functions 2세대(서울)**가 Admin SDK로 DB에 씀 (서비스 계정 키 파일 불필요) |

---

## 0. 설계 원칙

1. **앱은 Firestore를 직접 읽는다.** 별도 API 서버를 두지 않고 Flutter용 Firestore SDK로 읽고, 보안 규칙(Security Rules)으로 권한을 막습니다. 서버 코드가 줄어 1인 개발에 맞습니다.
2. **앱이 쓰는 데이터는 4가지뿐이다.** 내 정보(`users`), 찜(`saves`), 신고(`reports`), 제보(`submissions`), 프리미엄 신청(`premiumInterests`). 행사 데이터는 **서버(Cloud Functions)만** 씁니다.
3. **읽기 횟수를 아끼는 구조.** Firestore는 문서를 읽은 횟수만큼 비용이 듭니다. 홈 캘린더가 행사 150개를 각각 읽으면 앱을 한 번 열 때마다 150번 읽게 됩니다. 그래서 **한 달치 행사 요약을 문서 1개(`calendars/{yyyy-mm}`)로 묶어** 한 번에 읽게 합니다 (3절).
4. **날짜는 서울 기준 문자열 `YYYY-MM-DD`로 저장한다.** 시간대 변환 오류를 막고, 문자열 정렬이 곧 날짜 정렬이 됩니다. 기록용 시각(`createdAt` 등)만 Firestore `Timestamp`를 씁니다.
5. **사용자 식별은 Firebase 익명 로그인 UID.** 가입 없이 앱 첫 실행 때 자동으로 만들어집니다 (US-001). 나중에 소셜 로그인을 붙이면 같은 UID를 유지한 채 계정을 연결할 수 있습니다.
6. **Firestore 위치는 서울(`asia-northeast3`).** 한 번 정하면 바꿀 수 없으니 프로젝트 생성 시 꼭 확인합니다.

---

## 1. 전체 구조

```
Firestore
├── events/{eventId}                 행사 원본 (서버만 씀)
├── calendars/{yyyy-mm}              월별 행사 요약 묶음 (서버만 씀) ← 홈 캘린더가 읽음
├── featured/{weekStart}             주간 추천 (서버만 씀)
├── users/{uid}                      익명 사용자 정보 (본인만)
│   └── saves/{eventId}              찜 (본인만)
├── reports/{eventId_uid_yyyymmdd}   정보 오류 신고 (앱은 만들기만)
├── submissions/{autoId}             행사 제보 (앱은 만들기·내 것 읽기)
├── premiumInterests/{uid}           프리미엄 출시 알림 신청 (앱은 만들기만)
├── popupCandidates/{urlHash}        팝업 후보 글 (서버·관리자만)
├── popupGroups/{autoId}             팝업 후보 묶음 = 같은 팝업을 다룬 글 모음 (서버·관리자만)
├── fairCandidates/{venue}_{번호}     박람회 후보 = 코엑스·세텍·킨텍스 공식 일정 (서버·관리자만)
├── rankings/popular                 인기 순위 (서버만 씀, 누구나 읽기)
├── jobRuns/{jobName_scheduledAt}    예약 작업 실행 기록 (서버만)
└── waitlist/{emailHash}             랜딩 페이지 사전 신청 (서버만)

휴대폰 저장소 (shared_preferences)
└── 화면 설정값 7개 (6절)
```

**관계 요약**

| 관계 | 설명 |
|---|---|
| `events` 1 → N `calendars` | 행사 1개는 걸쳐 있는 달 수만큼 월 묶음에 요약으로 들어감 (11/20~12/10이면 11월, 12월 두 곳) |
| `events` 1 → N `users/*/saves` | 여러 사용자가 같은 행사를 찜함. 찜 문서 ID = 행사 ID |
| `events` 1 → N `reports` | 한 행사에 여러 신고 |
| `popupCandidates` N → 1 `popupGroups` | 같은 팝업을 다룬 글들이 한 묶음 (`groupId`) |
| `popupGroups` N → 1 `events` | 묶음을 등록하면 행사가 생기고 묶음과 그 안의 글에 `eventId`로 연결 |
| `submissions` N → 1 `events` | 제보를 등록하면 `eventId`로 연결 |
| `fairCandidates` 1 → 1 `events` | 박람회 후보를 등록하면 행사가 생기고 후보에 `eventId`로 연결 |

---

## 2. 컬렉션 상세

표기: **필수** = 항상 있음 / 선택 = 없을 수 있음

### 2-1. `events/{eventId}` — 행사 원본

- 문서 ID: 공공 API 수집분은 `{source}_{sourceId}` (예: `seoul_api_12345`) — 같은 행사를 다시 수집해도 덮어써서 중복이 생기지 않음. 수동 등록분은 Firestore 자동 ID.
- 쓰는 곳: Cloud Functions만 (FN-01 전시 수집, ADM-01 관리자 등록·수정)
- 읽는 곳: 앱(행사 상세, 검색, 찜 갱신), 공유 웹 페이지

| 필드 | 타입 | 필수 | 설명 | 예시 |
|---|---|---|---|---|
| `title` | string | 필수 | 행사명 (최대 80자) | "○○ 브랜드 성수 팝업" |
| `brand` | string | 선택 | 브랜드·주최 | "○○" |
| `category` | string | 필수 | `exhibition`(전시), `popup`(팝업), `fair`(박람회, 2026-12-16 추가 — **소비자용만**: 일러스트페어·리빙디자인페어·카페쇼처럼 누구나 표를 사서 들어가는 행사. 기업용 산업 전시는 넣지 않음). 값 목록은 `shared/event-schema.ts` `EVENT_CATEGORIES` | "popup" |
| `region` | string | 필수 | 지역 코드 (7절 코드표) | "seongsu" |
| `startDate` | string | 필수 | 시작일 `YYYY-MM-DD` (서울 기준) | "2026-12-01" |
| `endDate` | string | 필수 | 종료일 `YYYY-MM-DD` | "2026-12-20" |
| `months` | array\<string\> | 필수 | 걸쳐 있는 달 목록 (서버가 계산) | ["2026-12"] |
| `openingHours` | string | 선택 | 운영 시간 자유 텍스트 | "11:00~20:00 (월 휴무)" |
| `entry` | string | 선택 | 입장 방식 (2026-12-18): `walk_in` 현장 입장 / `reservation` 예약 필수 / `reservation_preferred` 예약 우선(현장 가능). 관리자 입력, 모르면 없음 | "reservation" |
| `i18n` | map | 선택 | 행사 정보 번역 (다국어 2단계, 2026-12-18): `{en, ja, zh, zh_Hant}` 각각 `{title, openingHours?}`. Google Cloud Translation(기계 번역)으로 서버가 채움. 앱 언어 키와 같음 | `{en: {title: "Chiikawa Pop-up"}}` |
| `i18nManual` | map | 선택 | 관리자가 직접 고친 번역 언어 `{en: true}`. 자동 번역이 덮지 않음 | |
| `needsTranslation` | bool | 선택 | 번역할 차례 (FN-01이 새로 만들거나 제목·운영 시간이 바뀐 행사, 일괄 번역 표시). FN-06이 번역하고 지움 | true |
| `admission` | string | 선택 | 입장료 (2026-12-18): `free` / `paid`. 전시(서울시 API)는 `IS_FREE`로 자동, 박람회는 관리자 웹이 전시장 입장료 글로 초안, 팝업은 관리자 입력 | "free" |
| `address` | string | 필수 | 도로명 주소 | "서울 성동구 연무장길 ..." |
| `geo` | geopoint | 선택 | 위도·경도 (카카오 로컬 API로 변환) | (37.54, 127.05) |
| `imageUrl` | string | 선택 | 대표 이미지 URL (4:5 권장) | "https://..." |
| `officialUrl` | string | 선택 | 공식 인스타·홈페이지·예매 페이지 | "https://instagram.com/..." |
| `sourceName` | string | 필수 | 화면에 보일 정보 출처 | "브랜드 공식 인스타그램" |
| `source` | string | 필수 | 데이터 출처 구분: `seoul_api` / `culture_api` / `manual` | "manual" |
| `sourceId` | string | 선택 | 원본 시스템의 ID (공공 API만) | "12345" |
| `status` | string | 필수 | `published`(공개) / `hidden`(운영자가 숨김) / `deleted`(삭제) | "published" |
| `searchTokens` | array\<string\> | 필수 | 검색용 두 글자 조각 (서버가 계산, 3-2절) | ["○○", "브랜", "랜드", "성수", ...] |
| `genres` | array\<string\> | 선택 | 관심 분류 (2026-12-26, `shared/event-genres.ts`). 종류마다 코드가 다르고 여러 개 가능. 전시 자동 수집은 제목(없으면 장소) 단어 규칙으로, 팝업·박람회는 관리자 폼이 제목으로 초안 → 운영자가 고침. 빈 배열이면 앱 홈 "전체"와 검색에서만 보임. 필드가 없으면 아직 분류 전 | ["fnb", "entertainment"] |
| | | | 전시 자동 수집은 제목이 그대로인 행사의 검색어에 번역 제목도 넣음 (2026-12-26: 예전엔 매일 덮어써 번역 검색어가 빠졌음) | |
| `createdAt` | timestamp | 필수 | 등록 시각 | |
| `updatedAt` | timestamp | 필수 | 마지막 수정 시각 | |
| `updatedBy` | string | 필수 | `job:collect-exhibitions` 또는 관리자 UID | |

**규칙**
- `endDate ≥ startDate`. 위반하면 서버가 저장을 거부합니다.
- 앱은 `status == "published"`인 문서만 읽을 수 있습니다 (보안 규칙).
- 행사는 실제로 지우지 않고 `status`만 `deleted`로 바꿉니다. 찜한 사용자에게 "정보가 내려간 행사예요"를 보여주려면 흔적이 필요하기 때문입니다 (PRD SCR-006 UC-06).

### 2-2. `calendars/{yyyy-mm}` — 월별 행사 요약 묶음

- 문서 ID: `2026-12`
- 쓰는 곳: Cloud Functions만. FN-01 수집이 끝날 때, 관리자 작업(ADM-01·02) 직후, 매일 새벽 FN-03 안전망에서 바뀐 달을 다시 만듦 (Firestore 트리거는 읽기 비용 때문에 쓰지 않음 — api.md 5-1)
- 읽는 곳: 앱 홈의 캘린더 보기·날짜별 행사 목록·리스트 보기 (API-001, API-005)

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `month` | string | 필수 | "2026-12" |
| `items` | array\<map\> | 필수 | 그 달에 하루라도 걸친 `published` 행사 요약 목록 (아래) |
| `count` | number | 필수 | `items` 개수 |
| `version` | number | 필수 | 다시 만들 때마다 1씩 증가 (앱 캐시 비교용) |
| `builtAt` | timestamp | 필수 | 만든 시각 |

`items`의 각 요소:

| 필드 | 타입 | 설명 |
|---|---|---|
| `id` | string | 행사 ID |
| `title` | string | 행사명 |
| `category` | string | 종류 |
| `region` | string | 지역 코드 |
| `startDate` / `endDate` | string | 기간 |
| `imageUrl` | string | 썸네일 이미지 URL |
| `i18n` | map | 언어별 제목 `{en: "...", ja: "...", zh, zh_Hant}` (번역이 있을 때만, 다국어 2단계). 앱은 앱 언어 제목, 없으면 원문 |
| `genres` | array\<string\> | 관심 분류 (있을 때만, 2026-12-26). 홈 관심 분류 칩과 카테고리 탭에 씀 |
| `entry` / `admission` | string | 입장 방식·입장료 (있을 때만, 2026-12-18). 앱 목록 카드 표시("무료 · 예약 필수")와 리스트 조건(무료만·예약 없이 가능)에 씀 |

**크기 점검**: Firestore 문서 하나는 최대 1MiB입니다. 요약 1개가 약 300바이트라 **약 3,000개까지** 들어갑니다. 목표인 월 100~150건의 20배 이상 여유가 있습니다.

### 2-3. `featured/{weekStart}` — 주간 추천 `[Should]`

- 문서 ID: 그 주 월요일 날짜 `2026-12-07`
- 쓰는 곳: 관리자 (ADM-06)
- 읽는 곳: 앱 홈 "이번 주 추천" (API-004)

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `weekStart` | string | 필수 | 월요일 날짜 |
| `items` | array\<map\> | 필수 | 최대 3개. 각 `{ eventId, title, category, region, startDate, endDate, imageUrl, isSponsored, order }` |
| `updatedAt` | timestamp | 필수 | |

> `isSponsored=true`인 추천에는 앱에서 반드시 "광고" 라벨을 붙입니다 (US-018 AC2).

### 2-4. `users/{uid}` — 익명 사용자

- 문서 ID: Firebase 익명 로그인 UID
- 쓰는 곳: 앱 (본인 문서만), 서버
- 읽는 곳: 앱 (본인), 서버 (푸시 발송 시 토큰 조회)

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `platform` | string | 필수 | `ios` / `android` |
| `appVersion` | string | 필수 | "1.0.0" |
| `fcmFid` | string | 선택 | 푸시 주소 (FCM 설치 ID). 알림 허용 시 제보할 때와 하루 1번 저장 (PUSH-01). 제보 등록 알림(ADM-05)·관리자 개별 발송(ADM-10)에 사용. 발송 실패로 무효가 되면 서버가 지움 |
| `fcmFidAt` | timestamp | 선택 | `fcmFid` 저장 시각 |
| `lang` | string | 선택 | 앱 언어 `ko`·`en`·`ja`·`zh`·`zh_Hant` (다국어 3단계, 2026-12-18). `fcmFid`와 함께 저장하고 언어를 바꾸면 바로 다시 저장. 개별 푸시(ADM-05·10) 언어 |
| `createdAt` | timestamp | 필수 | 첫 실행 시각 |
| `lastSeenAt` | timestamp | 필수 | 마지막 실행 시각 (하루 1번만 갱신해 쓰기 횟수 절약) |

### 2-5. `users/{uid}/saves/{eventId}` — 찜

- 문서 ID: 행사 ID (같은 행사를 두 번 찜할 수 없음)
- 쓰는 곳: 앱 (본인)
- 읽는 곳: 앱 (본인), 서버 (NSM 집계, 주최측 리포트)
- **오프라인**: Firestore 휴대폰 캐시 덕분에 인터넷 없이도 찜·해제·목록 보기가 되고, 연결되면 자동으로 서버에 반영됩니다 (US-007 AC3).

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `eventId` | string | 필수 | 행사 ID |
| `title` | string | 필수 | 찜할 때의 행사명 (오프라인 표시용) |
| `category` | string | 필수 | |
| `region` | string | 필수 | |
| `startDate` / `endDate` | string | 필수 | 찜할 때의 기간 (알림 예약 기준) |
| `imageUrl` | string | 선택 | |
| `address` | string | 선택 | |
| `savedAt` | timestamp | 필수 | 찜한 시각 (주간 찜 수 NSM 집계 기준) |
| `syncedAt` | timestamp | 선택 | 행사 원본과 마지막으로 비교한 시각 (PRD SCR-006 "1시간" 규칙). **휴대폰 시각**으로 씀 — 서버 시각은 오프라인에서 확정 전까지 null로 읽혀 매번 다시 비교하게 되기 때문 |
| `i18n` | map | 선택 | 언어별 제목 `{en: "..."}` (다국어 3단계). 찜 알림 제목을 앱 언어로. 찜할 때와 API-010 비교 때 저장 |
| `changed` | string | 선택 | 최근 비교 결과: `period`(기간 바뀜) / `removed`(내려감). `removed`인 찜은 알림을 예약하지 않음. 다시 공개되면 지움 |

> **찜을 서버에 두는 이유**: ① 주간 찜 수(NSM)를 정확히 셀 수 있음 ② 주최측에 "이 팝업을 N명이 찜했어요" 리포트를 줄 수 있음 (blueprint 5-1 B2B 수익) ③ 나중에 소셜 로그인을 붙이면 휴대폰을 바꿔도 찜이 유지됨.

### 2-6. `reports/{eventId}_{uid}_{yyyymmdd}` — 정보 오류 신고 `[Should]`

- 문서 ID 규칙 덕분에 **같은 사람이 같은 행사를 하루 2번 신고할 수 없습니다** (US-016 AC3). 이미 있으면 보안 규칙이 거부합니다.
- 쓰는 곳: 앱 (만들기만), 관리자 (처리 상태 변경)

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `eventId` | string | 필수 | |
| `uid` | string | 필수 | 신고한 사용자 |
| `reason` | string | 필수 | `period` / `place` / `hours` / `ended` / `other` |
| `memo` | string | 선택 | 기타 사유 (최대 100자) |
| `day` | string | 필수 | 신고한 날 `yyyymmdd` (서울). 보안 규칙이 문서 ID와 맞는지 확인 |
| `status` | string | 필수 | `open`(접수) / `resolved`(수정함) / `rejected`(문제없음) |
| `createdAt` | timestamp | 필수 | |
| `resolvedAt` | timestamp | 선택 | |

### 2-7. `submissions/{autoId}` — 행사 제보 `[Should]`

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `uid` | string | 필수 | 제보자 |
| `title` | string | 필수 | 행사명 (최대 50자) |
| `url` | string | 필수 | 링크 (`http://` 또는 `https://`로 시작) |
| `region` | string | 선택 | 지역 코드 또는 `unknown` |
| `status` | string | 필수 | `pending`(대기) / `registered`(등록됨) / `rejected`(반려) |
| `eventId` | string | 선택 | 등록되면 연결된 행사 ID |
| `notifiedAt` | timestamp | 선택 | 제보자에게 등록 알림을 보낸 시각 |
| `resolvedAt` | timestamp | 선택 | 처리(등록됨·반려) 시각 |
| `resolvedBy` | string | 선택 | 처리한 관리자 UID |
| `createdAt` | timestamp | 필수 | |

### 2-8. `premiumInterests/{uid}` — 프리미엄 출시 알림 신청 `[Should]`

- 문서 ID가 UID라 1인 1회만 신청됩니다 (US-019 AC3).

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `uid` | string | 필수 | |
| `createdAt` | timestamp | 필수 | |

### 2-9. `popupCandidates/{urlHash}` — 팝업 후보 글 (운영용)

- 문서 ID: 원문 URL의 SHA-1 해시 앞 20자 → 같은 글이 다시 수집돼도 중복되지 않음
- 쓰는 곳: FN-02 팝업 후보 수집(만들기·묶기), 관리자 (ADM-03, 묶음 단위로 상태 변경)
- 앱은 접근 불가

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `keyword` | string | 필수 | 검색어 (예: "성수 팝업스토어") |
| `region` | string | 필수 | 검색어의 지역 코드 |
| `title` | string | 필수 | 검색 결과 제목 (HTML 태그 제거) |
| `url` | string | 필수 | 원문 링크 |
| `channel` | string | 필수 | `naver_blog` / `naver_news` / `web` |
| `postedAt` | string | 선택 | 원문 게시일 `YYYY-MM-DD` |
| `facts` | map | 선택 | 제목·검색 요약에서 뽑은 사실 정보: `start`·`end`(`YYYY-MM-DD`), `address`("서울 성동구 연무장길 31-1"), `hours`("11:00~21:00"). 하나도 못 찾으면 없음 |
| `groupId` | string | 선택 | 속한 묶음 (`popupGroups` 문서 ID). FN-02가 수집 직후 채움 |
| `collectedAt` | timestamp | 필수 | 수집 시각 |
| `status` | string | 필수 | 묶음 상태를 따름: `new` / `registered` / `rejected` / `duplicate` / `deleted` / `expired` (2-13) |
| `eventId` | string | 선택 | 등록 시 연결된 행사 ID |
| `reviewedAt` | timestamp | 선택 | 운영자 검토 시각 |

> blueprint 6-3 스크래핑 원칙에 따라 **제목·링크·게시일과 사실 정보만 저장**합니다. 검색 요약(description) 문장은 사실 정보를 뽑는 데만 쓰고 저장하지 않으며, 블로그 본문·사진·작성자 정보도 저장하지 않습니다 (2026-12-14 결정).

### 2-13. `popupGroups/{autoId}` — 팝업 후보 묶음 (운영용)

- 같은 팝업을 다룬 블로그·기사를 하나로 묶은 것. 운영자는 글이 아니라 **묶음 하나 = 팝업 하나**로 한 번만 판단합니다
- 쓰는 곳: FN-02(만들기, 새 글 붙이기, 오래되거나 끝난 묶음 `expired`), 관리자 ADM-03(상태 변경), ADM-09(`draftImage`)
- 묶는 방법 (2026-12-30 변경, `shared/popup-match.ts`·`functions/src/jobs/popup-groups.ts`, AI 없음): 같은 지역에서 팝업명 단어(예: "닷생본부")가 맞거나, 일부만 겹쳐도 주소·기간이 같으면 한 묶음. 팝업명이 맞아도 주소가 다르거나 기간이 겹치지 않으면 따로 두고 관리자 웹에 "비슷한 후보"로 표시. 주소만 같은 것, 지역이 다른 것, 모음글("팝업 10곳 총정리")은 묶지 않음. 마지막 글이 45일 안인 묶음에는 새 글도 붙음 → 이미 처리한 팝업은 다시 보이지 않음 (처리한 묶음에는 양쪽 팝업명이 모두 맞거나, 두 제목에 같은 이름이 나오고 새 글에 다른 팝업명이 없을 때만 붙음, 2027-01-02 변경: 팝업명을 잘못 뽑은 제목이 새 후보로 다시 올라오던 문제). 새로 수집한 모음글은 `expired`로 저장해 목록에 올리지 않음(2027-01-02, 이미 본 팝업을 매일 다시 나열하므로)
- 앱은 접근 불가

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `region` | string | 필수 | 지역 코드 (묶음은 지역 안에서만) |
| `title` | string | 필수 | 대표 제목 (기사 제목 우선, 없으면 가장 먼저 올라온 글) |
| `tokens` | array<string> | 필수 | 구별 단어 (최대 12개). 글이 하나면 그 제목의 단어 모두, 새 글이 붙으면 더함. 다음 새 글을 붙일 때 비교 |
| `count` · `newsCount` | number | 필수 | 글 수 · 그중 기사 수 |
| `firstPostedAt` · `lastPostedAt` | string | 필수 | 첫 글·마지막 글 게시일 `YYYY-MM-DD` |
| `genre` | string | 선택 | 분류 (2026-12-16): `fashion_beauty`(패션/뷰티) · `fnb`(F&B) · `entertainment`(엔터테인먼트) · `living`(리빙) · `tech`(IT/테크) · `other`(기타). FN-02가 묶음을 만들 때 대표 제목·구별 단어로 한 번 매김 (`shared/candidate-categories.ts`). 없으면 관리자 웹이 같은 규칙으로 매겨 보여 줌 |
| `genreHints` | array<string> | 선택 | 분류 근거로 찾은 단어 |
| `genreManual` | boolean | 선택 | 운영자가 분류를 고쳤으면 `true` |
| `votes` | map | 필수 | 글들의 사실 정보 표: `{start, end, address, hours}` 각각 값 → 그 값을 말한 글 수. 관리자 웹은 가장 많이 나온 값을 "글에서 찾은 정보"로 보여 줌 |
| `status` | string | 필수 | `new`(처리 전) / `registered`(등록함) / `rejected`(팝업 아님) / `duplicate`(이미 있음) / `deleted`(운영자가 목록에서 삭제. 문서는 남겨 같은 팝업의 새 글이 다시 보이지 않게 함, 2026-12-16) / `expired`(처리 없이 마지막 글 후 28일 지났거나, `votes.end`의 가장 많은 값이 오늘보다 앞섬. 28일로 만료된 묶음은 새 글이 붙으면 다시 `new`, 끝난 묶음은 다시 열지 않음) |
| `eventId` | string | 선택 | 등록 시 연결된 행사 ID |
| `draftImage` | map | 선택 | ADM-09가 새 행사 폼용으로 찾아 Storage에 복사해 둔 대표 이미지 `{imageUrl, from, via: search·post, at}`. 폼을 다시 열면 이 값을 씀("다시 찾기"는 새로 찾아 덮어씀) |
| `createdAt` · `updatedAt` · `reviewedAt` | timestamp | 필수·필수·선택 | |

> **Storage `event-images/`** (2026-12-14): 대표 이미지는 ADM-09가 서버 권한으로만 올리고(`storage.rules`는 직접 읽기·쓰기 모두 막음), 앱·관리자 웹은 다운로드 토큰이 붙은 주소(`events.imageUrl`)로 봅니다. 폴더: `upload/`(파일 올리기), `url/`(주소로 가져오기), `group-{묶음ID}/`(자동 찾기). 교체된 이미지는 지우지 않고 남습니다(용량이 커지면 정리 작업 추가). 2026-12-16부터 저장할 때 줄여서 올리고(ADM-09), 그 전에 올라간 63장도 `scripts/optimize-event-images.mjs`로 같은 주소·토큰 그대로 줄였습니다(17.4MB → 3.9MB). 원본 백업: `backup/event-images-20261216/`.

### 2-10. `jobRuns/{함수이름}_{예정시각}` — 예약 작업 실행 기록 (운영용)

예약 실행은 재시도 등으로 같은 실행이 두 번 처리될 수 있습니다. 문서 ID를 `{함수이름}_{예정시각}`(예: `collectExhibitions_2026-12-12T05:00`)으로 먼저 만들고, 이미 있으면 건너뜁니다.

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `name` | string | 필수 | 함수 이름 (예: `collectExhibitions`) |
| `scheduledAt` | timestamp | 필수 | 예정 시각 |
| `startedAt` / `finishedAt` | timestamp | 필수/선택 | |
| `result` | map | 선택 | `{ fetched, created, updated, skipped }` 같은 건수 |
| `error` | string | 선택 | 실패 메시지 |
| `attempts` | number | 필수 | 시도 횟수 (실패 후 재시도하면 늘어남) |
| `expireAt` | timestamp | 필수 | 만든 지 30일 뒤. Firestore TTL 정책(`firestore.indexes.json`의 `fieldOverrides`)이 이 시각 뒤 자동 삭제 (8절) |

### 2-12. `feedback/{autoId}` — 피드백 (설정 > 피드백 보내기)

- 쓰는 곳: 앱(만들기만), 관리자 웹 ADM-08(`readAt`만)
- 읽는 곳: 관리자 웹 `/feedback`만 (규칙). 메일로 보내지 않고 여기서 봅니다 (2026-12-14 결정)
- 지우기: 없음 (앱·관리자 모두 불가)

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `uid` | string | 필수 | 보낸 사용자 (익명 UID) |
| `text` | string | 필수 | 피드백 글 1~1000자 |
| `platform` | string | 필수 | `iOS` / `android` 등 (20자 이하) |
| `appVersion` | string | 선택 | 앱 버전 |
| `createdAt` | timestamp | 필수 | 서버 시각 |
| `readAt` | timestamp | 선택 | 관리자가 읽음 표시한 시각 (없으면 안 읽음) |

### 2-14. `rankings/popular` — 인기 순위 (많이 찜한 곳)

- 쓰는 곳: 서버만 (FN-04 `rankPopular`, 1시간마다 덮어쓰기)
- 읽는 곳: 앱 검색 화면(SCR-005 C-02b). 누구나 읽기 (행사별 찜 수 합계만 있고 개인 정보 없음)
- 만드는 법: 이번 달·다음 달 `calendars`에서 끝나지 않은 행사마다 `saves` 컬렉션 그룹 `eventId ==` count 집계 (행사당 읽기 1회, 약 80건 × 24회/일) → 찜 1개 이상만, 찜 많은 순 → 곧 끝나는 순 → 이름순으로 10개

| 필드 | 타입 | 설명 |
|---|---|---|
| `items` | array | `calendars` 항목 모양(`id`, `title`, `category`, `region`, `startDate`, `endDate`, `imageUrl`) + `saves`(찜 수). 앱은 그사이 끝난 행사를 빼고 앞 5개만 보여 줌 (찜 수는 화면에 보이지 않음) |
| `today` | string | 계산한 날 (서울, YYYY-MM-DD) |
| `updatedAt` | timestamp | 계산 시각 |

### 2-15. `fairCandidates/{venue}_{sourceId}` — 박람회 후보 (운영용, 2026-12-16)

- 쓰는 곳: FN-05 `collectFairCandidates` (매주 월·목요일, 만들기·갱신. 삭제한 후보와 전시장·시작일·행사명이 같은 행사는 번호가 바뀌어도 새로 만들지 않음, 2026-12-18), 관리자 웹 ADM-11 (상태만)
- 읽는 곳: 관리자 웹 `/fair-candidates`, `/events/new?fair=`. 앱은 읽지 않음
- 문서 ID: `coex_{상세 주소 SHA-1 앞 16자}`, `setec_{sIdx}`, `kintex_{seq}`
- 저장하는 것: 전시장 공식 일정의 **사실 정보만** (행사명·기간·장소·분류·포스터 주소·관람 시간·입장료·주최·홈페이지). 행사 소개 글과 담당자 이름·이메일·전화번호는 저장하지 않음

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `venue` | string | 필수 | `coex` · `setec` · `kintex` (이름·지역·주소는 `shared/fair-venues.ts`) |
| `sourceId` | string | 필수 | 전시장 안의 번호 |
| `url` | string | 필수 | 전시장 상세 페이지 |
| `title` | string | 필수 | 전시장이 적은 행사명 그대로 |
| `startDate`, `endDate` | string | 필수 | YYYY-MM-DD |
| `hall` | string | 선택 | 관람 장소 (Hall C, 제1전시실, 전시홀 6B 등) |
| `kind` | string | 선택 | 전시장 분류 (Exhibition, Pop-up/Event, 전시회, 문화행사 등) |
| `imageUrl` | string | 선택 | 전시장 포스터 주소 (등록할 때 ADM-09가 Storage로 복사) |
| `detail` | map | 선택 | `hours`·`fee`·`organizer`·`homepage`. 없으면 상세를 못 읽은 것 → 다음 실행에서 다시 읽음 |
| `audience` | string | 필수 | 분류 (2026-12-16): `b2c` · `b2b` · `seminar`(세미나/학회) · `education`(교육: 유학·이민·입시) · `career`(취/창업: 창업·프랜차이즈·채용) · `other`(기타). FN-05가 제목·전시장 분류 단어로 매김 (`shared/candidate-categories.ts`). 2026-12-16 전에 저장된 `consumer`·`unsure`·`trade`는 관리자 웹이 제목으로 다시 매겨 보여 주고 다음 수집에서 바뀜 |
| `audienceManual` | boolean | 선택 | 운영자가 분류를 고쳤으면 `true` → FN-05가 다시 매기지 않음 |
| `hints` | array | 필수 | 분류 단서 단어 (`+페어`, `-산업` 등) |
| `status` | string | 필수 | `new` → `registered`·`rejected`·`duplicate`·`deleted`(목록에서 삭제, 다시 수집하지 않음) (운영자) 또는 `expired` (FN-05, 처리 안 한 채 끝남) |
| `eventId` | string | 선택 | 등록한 행사 |
| `reviewedAt` | timestamp | 선택 | 처리 시각 |
| `firstSeenAt`, `lastSeenAt` | timestamp | 필수 | 처음·마지막으로 일정에서 본 시각 |

> 색인 `status` + `endDate`: 관리자 목록은 끝나지 않은 `new`만 읽음 (2026-12-16). FN-05 만료 처리는 `status == new` 하나로 읽고 날짜는 코드에서 거름 (수백 건 이하).

### 2-11. `waitlist/{emailHash}` — 출시 전 사전 신청 (랜딩 페이지)

- 쓰는 곳: 랜딩 페이지(WEB-02)가 부르는 Cloud Function `joinWaitlist`만. 브라우저에서 Firestore에 직접 쓰지 않음

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `email` | string | 필수 | 신청 이메일 (개인정보 → 처리방침에 명시, 출시 안내 후 삭제) |
| `variant` | string | 필수 | 본 UVP 문구 버전 (A/B 테스트) |
| `createdAt` | timestamp | 필수 | |

---

## 3. 핵심 설계 결정

### 3-1. 기간이 겹치는 행사 찾기 → `months` 배열

"12월에 하루라도 열리는 행사"는 `startDate ≤ 12/31 AND endDate ≥ 12/1`이라 조건이 두 필드에 걸칩니다. Firestore에서 이런 조건은 색인 설정이 까다롭고 비용도 큽니다. 그래서 서버가 저장할 때 **걸쳐 있는 달 목록(`months`)**을 미리 계산해 두고, 월 묶음을 만들 때 `months array-contains "2026-12"` 한 조건으로 찾습니다.

### 3-2. 검색 → 두 글자 조각(`searchTokens`)

Firestore에는 "글자가 포함된 문서 찾기" 기능이 없습니다. 그래서 서버가 `title`과 `brand`를 공백 없이 소문자로 바꾼 뒤 **두 글자씩 잘라** 저장합니다.

- 예: "성수 팝업" → 공백 제거 "성수팝업" → ["성수", "수팝", "팝업"]
- 앱 검색: 검색어의 **첫 두 글자 조각**으로 `searchTokens array-contains`를 조회한 뒤, 전체 검색어가 포함됐는지는 앱에서 한 번 더 거릅니다.
- 행사 수가 수천 건 수준인 동안은 충분합니다. 1만 건을 넘으면 Algolia 같은 검색 서비스(Firebase 확장 기능 있음)를 검토합니다.

### 3-3. 리스트 보기 → 따로 읽지 않음

홈은 이번 달 6주 달력에 걸친 월 묶음(최대 3개)을 이미 읽습니다. 리스트 보기의 기간(오늘·이번 주말·이번 주·이번 달)은 모두 **오늘부터 이번 달 말 또는 이번 주 일요일까지**라 이 범위 안에 들어갑니다. 그래서 리스트는 **앱이 받아 둔 묶음에서 계산**하고 추가 읽기가 없습니다 (API-005).

> 사용자가 캘린더에서 다른 달로 넘겨 둔 상태에서 리스트로 바꿔도, 리스트는 항상 "오늘 기준"이므로 이번 달 묶음(캐시)을 씁니다.

### 3-4. 읽기 비용 추정

| 동작 | 읽는 문서 수 |
|---|---|
| 앱 실행 → 홈 (6주 달력이 걸치는 달 최대 3개 + 추천 1) | 최대 4 |
| 달 넘기기 (처음 보는 달) | 1 |
| 행사 상세 1번 | 1 |
| 내 캘린더 갱신 (찜 20개 기준, 30개씩 조회) | 20 |
| 검색 1번 (결과 20개) | 최대 20 |

→ 1회 사용에 대략 **10~40번** 읽습니다. 행사를 하나씩 읽는 구조(1회 150번 이상)보다 4~15배 적습니다. 비용 추정은 api.md 8절에 있습니다.

---

## 4. 보안 규칙 (Firestore Security Rules) 초안

> 실제 규칙은 루트의 `firestore.rules`. 바꾸면 `cd rules-test && npm install && npm test`로 검사합니다 (Firestore 에뮬레이터, 실제 프로젝트에 접속하지 않음). 앱·관리자 웹이 보내는 문서 모양을 바꿀 때도 테스트의 예시 데이터를 함께 고칩니다.

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{db}/documents {

    function signedIn() { return request.auth != null; }
    function isMe(uid) { return signedIn() && request.auth.uid == uid; }
    function isAdmin() { return signedIn() && request.auth.token.admin == true; }

    // 행사·월 묶음·추천: 누구나 읽기, 앱은 쓰기 불가 (서버는 Admin SDK라 규칙 무시)
    match /events/{id} {
      // 목록 조회는 반드시 where('status', '==', 'published')를 붙여야 규칙을 통과함
      // 숨김·삭제된 행사는 읽기 거부 → 앱은 "찾을 수 없음/정보가 내려감"으로 처리
      allow read: if resource.data.status == 'published' || isAdmin();  // 관리자는 숨김·삭제 행사도 읽음 (수정 화면)
      allow write: if false;
    }
    match /calendars/{month} { allow read: if true; allow write: if false; }
    match /featured/{week}   { allow read: if true; allow write: if false; }

    // 내 정보와 찜: 본인만
    match /users/{uid} {
      allow read, write: if isMe(uid);
      match /saves/{eventId} {
        allow read, delete: if isMe(uid);
        allow create, update: if isMe(uid)
          && request.resource.data.eventId == eventId
          && request.resource.data.keys().hasOnly(
               ['eventId','title','category','region','startDate','endDate',
                'imageUrl','address','savedAt','syncedAt','changed']);
      }
    }

    // 신고: 만들기만, 문서 ID에 내 UID가 들어가야 함, 덮어쓰기 불가
    match /reports/{reportId} {
      allow create: if signedIn()
        && reportId == request.resource.data.eventId + '_' + request.auth.uid + '_' + request.resource.data.day
        && request.resource.data.uid == request.auth.uid
        && request.resource.data.reason in ['period','place','hours','ended','other']
        && (!('memo' in request.resource.data) || request.resource.data.memo.size() <= 100);
      allow read, update: if isAdmin();   // 관리자 웹에서 신고 처리 (ADM-04)
      allow delete: if false;
    }

    // 제보: 만들기 + 내 것 읽기
    match /submissions/{id} {
      allow create: if signedIn()
        && request.resource.data.keys().hasOnly(['uid','title','url','region','status','createdAt'])
        && request.resource.data.uid == request.auth.uid
        && request.resource.data.status == 'pending'
        && request.resource.data.title is string
        && request.resource.data.title.size() >= 1
        && request.resource.data.title.size() <= 50
        && request.resource.data.url is string
        && request.resource.data.url.size() <= 500
        && request.resource.data.url.matches('^https?://.+')
        && request.resource.data.createdAt == request.time;
      allow read: if (signedIn() && resource.data.uid == request.auth.uid) || isAdmin();
      allow update, delete: if false;   // 상태 변경은 ADM-05 함수가 처리 (푸시 발송 포함)
    }

    // 프리미엄 신청: 내 UID 문서 1개만 만들기
    match /premiumInterests/{uid} {
      allow create: if isMe(uid);
      allow read: if isMe(uid);
      allow update, delete: if false;
    }

    // 운영용: 앱 접근 불가
    // 팝업 후보·묶음 (ADM-03): 만들기는 FN-02만, 관리자는 읽기와 상태 바꾸기만
    match /popupCandidates/{id} {
      allow read: if isAdmin();
      allow update: if isAdmin()
        && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['status','reviewedAt','eventId'])
        && request.resource.data.status in ['registered','rejected','duplicate'];
      allow create, delete: if false;
    }
    match /popupGroups/{id} { /* popupCandidates와 같음 */ }
    match /fairCandidates/{id} { /* popupCandidates와 같음 (ADM-11) */ }
    match /jobRuns/{id}         { allow read, write: if false; }
    match /waitlist/{id}        { allow read, write: if false; }
  }
}
```

> - `reports` 문서에는 규칙 검사를 위해 `day`(`yyyymmdd`) 필드를 함께 저장합니다.
> - Cloud Functions는 Admin SDK를 쓰므로 위 규칙의 영향을 받지 않습니다. 같은 프로젝트 권한으로 동작해 **서비스 계정 키 파일을 만들거나 보관하지 않습니다.**
> - 관리자 권한(`admin: true`)은 사용자 지정 클레임으로만 부여합니다 (api.md 5-2).
> - 배포 전에 Firebase 에뮬레이터로 규칙을 테스트합니다.

---

## 5. 색인 (Composite Index)

| 컬렉션 | 필드 | 용도 |
|---|---|---|
| `events` | `searchTokens` (배열 포함) + `status` + `endDate` 내림차순 | 검색 (API-003) |
| `events` | `months` (배열 포함) + `status` | 월 묶음 만들기 (FN-03, 서버) |
| `events` | `source` + `sourceId` | 공공 API 중복 확인 (FN-01, 서버) |
| `events` | `status` + `updatedAt` 내림차순 | sitemap 생성 (WEB-05), 관리자 행사 목록 |
| `events` | `status` + `category` (+ `region`) + `updatedAt` 내림차순 | 관리자 행사 목록 종류·지역 필터 (색인 3개: 종류, 지역, 종류+지역) |
| `popupGroups` | `status` + `lastPostedAt` 내림차순 | 관리자 후보 묶음 목록 (ADM-03) |
| `fairCandidates` | `status` + `endDate` | 관리자 박람회 후보 목록, 끝난 후보 제외 (ADM-11) |
| `reports` | `status` + `createdAt` 오름차순 | 관리자 미처리 신고 (오래된 순, ADM-04) |
| `reports` | `status` + `resolvedAt` 내림차순 | 관리자 처리된 신고 (최근 순, ADM-04) |
| `submissions` | `status` + `createdAt` 내림차순 | 관리자 제보 목록 |
| `saves` (컬렉션 그룹) | `savedAt` | 주간 찜 수 집계 (NSM) |
| `saves` (컬렉션 그룹) | `eventId` | 행사별 찜 수 (주최측 리포트) |

색인 정의는 `firestore.indexes.json`으로 관리하고 Firebase CLI로 배포합니다.

---

## 6. 휴대폰 저장소 (LS, `shared_preferences`)

서버에 둘 필요가 없는 화면 설정값만 휴대폰에 둡니다. 앱을 지우면 함께 사라집니다.

| ID | 키 | 내용 | 기본값 |
|---|---|---|---|
| LS-01 | `onboarding_done` | 온보딩 완료 여부 | false |
| LS-02 | `selected_regions` | 선택 지역 코드 목록 (빈 배열 = 전체 지역) | [] |
| LS-03 | `selected_category` | 종류 필터 (`all` / `exhibition` / `popup`) | all |
| LS-05 | `notify_enabled` | 앱 안의 종료 알림 켜기 여부 | true |
| LS-06 | `notify_prompt_shown` | 알림 허용 안내(SCR-018)를 보여줬는지 | false |
| LS-07 | `premium_applied` | 프리미엄 신청 여부 (서버 확인 전 빠른 표시용) | false |
| LS-08 | `report_log` | 오늘 신고한 행사 ID 목록 (시트 열 때 바로 "이미 알려주셨어요" 표시용) | [] |
| LS-10 | `launch_count` | 앱 실행 횟수 (iOS 추적 허용 질문 시점 판단, api.md 3-3) | 0 |
| LS-11 | `att_prompted` | iOS 추적 허용 질문을 했는지 (iOS만) | false |
| LS-12 | `home_view_mode` | 홈 보기 방식 (`calendar` / `list`). 값이 없으면 원격 설정 `home_default_view`(기본 `list`, 2026-12-15 캘린더→리스트) 사용 | 없음 |
| LS-13 | `list_period` | 리스트 보기 기간 (`today` / `weekend` / `week` / `month`) | `week` |
| LS-14 | `list_sort` | 리스트 보기 정렬 (`ending` 종료 임박순 / `newest` 새로 열린 순) | `ending` |

> **광고 관련 데이터는 서버 DB에 저장하지 않습니다.** 광고 동의 상태는 Google UMP SDK가, 추적 허용 여부는 iOS가 직접 관리합니다. 광고 노출·수익은 AdMob과 Firebase Analytics(`ad_impression`)에서 집계합니다.

> PRD v0.1의 LS-04(찜)은 `users/{uid}/saves`로, LS-09(기기 ID)는 Firebase 익명 로그인 UID로 옮겼습니다. 번호는 다른 문서와 맞추기 위해 비워 둡니다.

**로컬 알림 (NOTI-01·02)**: 종료 3일 전 알림과 오픈 전날 알림(NOTI-02, 2026-12-18, 찜 문서의 `startDate` 사용)은 서버 푸시가 아니라 휴대폰에서 예약합니다 (`flutter_local_notifications`). 찜 목록(`saves`)을 기준으로 앱 실행·찜·해제·기간 변경 때마다 다시 계산합니다.

---

## 7. 코드표

**지역 (`region`)**

| 코드 | 이름 | 코드 | 이름 |
|---|---|---|---|
| `seongsu` | 성수 | `euljiro` | 을지로 |
| `yongsan` | 용산 | `apgujeong` | 압구정 |
| `hongdae` | 홍대 | `sinsa` | 신사 |
| `hapjeong` | 합정 | `samseong` | 삼성 |
| `songpa` | 송파 | `gangnam` | 강남 |
| `jongno` | 종로 | `yeouido` | 여의도 (2026-12-26 추가) |
| | | `unknown` | 잘 모르겠어요 (제보 전용) |

> 공공 API 전시는 주소의 구·동으로 지역을 정합니다. 12개 지역에 해당하지 않으면 **저장하지 않습니다** (blueprint v0.3 범위).
>
> **구·동 → 지역 연결 표**: `shared/region-areas.json` (판정 함수 `shared/region-areas.ts`의 `regionFromArea`). 카카오 로컬 API(EXT-04)로 얻은 법정동·행정동 이름의 앞부분으로 맞추고, 위에서부터 처음 맞는 규칙을 씁니다. **규칙에 없는 동은 가까워도 예외로 넣지 않습니다** (2026-12-14 결정: 예) 홍익대 와우산로 94는 창전동이라 홍대 밖). 요약:
>
> | 지역 | 범위 |
> |---|---|
> | 성수 | 성동구 성수동1·2가 |
> | 홍대 / 합정 | 마포구 서교·동교·연남·상수동 / 합정·망원동 |
> | 여의도 | 영등포구 여의도동 (더현대 서울·IFC몰 포함). 영등포동·문래동 등은 밖 |
> | 압구정 / 신사 / 삼성 | 강남구 압구정·청담동(행정동 압구정동에 속한 도산공원 일대 포함) / 신사동 / 삼성동 |
> | 강남 | 강남구의 나머지 + 서초구 서초·반포동 |
> | 용산 · 송파 · 종로 | 각 구 전체 |
> | 을지로 | 중구 도심(을지로·충무로·명동·회현·소공·정동·서소문·광희동 등, DDP 포함). 신당·황학·중림·장충동은 밖 |

**종류 (`category`)**: `exhibition` 전시 / `popup` 팝업

**신고 사유 (`reason`)**: `period` 기간 / `place` 장소 / `hours` 운영 시간 / `ended` 이미 끝남 / `other` 기타

---

## 8. 데이터 수명

| 데이터 | 보관 |
|---|---|
| `events` | 계속 보관 (검색의 "끝났어요" 구역, 찜 기록에 필요). 종료 1년이 지나면 `status=deleted` 검토 |
| `calendars` | 지난 달도 보관 (달력을 뒤로 넘길 때 필요). 13개월보다 오래된 묶음은 삭제 |
| `popupCandidates`, `popupGroups`, `fairCandidates` | `rejected`·`duplicate`·`deleted`·`expired`는 90일 뒤 삭제 |
| `jobRuns` | 30일 뒤 삭제 (Firestore TTL 정책 사용) |
| `users`, `saves` | 사용자가 앱을 지워도 서버에 남음 → 마지막 실행(`lastSeenAt`) 후 1년이 지나면 삭제. **개인정보 처리방침에 명시** |
