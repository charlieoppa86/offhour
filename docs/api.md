# 오프아워(Offhour) API 설계

| 항목 | 내용 |
|---|---|
| 문서 버전 | v0.4 (초안) — 관리자 웹을 **Next.js(정적 내보내기)**로 변경, 관리자 웹 상세(4-2) 추가 · v0.3: Vercel 제거, **Firebase 통합**, **Google AdMob** 추가, SEO 점검표, **홈 리스트 보기**(API-005 재정의, ADS-04, 원격 설정 키) 추가, 광고는 1차 업데이트로 |
| 작성일 | 2026-12-12 |
| 근거 문서 | [blueprint.md](./blueprint.md), [prd.md](./prd.md), [db.md](./db.md) |
| 기술 기반 | 앱: Flutter + Firebase SDK + Google Mobile Ads(AdMob) / 웹·서버: Firebase Hosting + Cloud Functions(2세대, 서울) / 관리자 웹: Next.js 정적 내보내기 + Firebase JS SDK |

> **용어**: 여기서 "API"는 HTTP 주소만 뜻하지 않습니다. 앱이 Firestore를 직접 읽고 쓰는 동작에도 API 번호를 붙였습니다. PRD의 `API-001` 같은 번호가 그대로 이 문서의 항목을 가리킵니다.

---

## 0. 전체 구조

```
┌──────────────────── Flutter 앱 (iOS·Android) ────────────────────┐
│ Firebase: Auth(익명) · Firestore · Analytics · Crashlytics ·       │
│           Messaging · Remote Config                                │
│ Google Mobile Ads(AdMob) + UMP(동의 메시지) · 로컬 알림(NOTI-01)    │
└──────┬──────────────────────────────────────────────┬─────────────┘
       │ ① 읽기·쓰기 (보안 규칙)  API-001~011            │ ④ 광고 요청 ADS-01~04
       ▼                                                ▼
┌──────────────── Google Firebase 프로젝트 (하나) ────────────┐   Google AdMob
│ Cloud Firestore (서울 asia-northeast3)                       │   (Firebase와 연결 →
│ Authentication · Cloud Messaging · Remote Config · Analytics │    광고 수익이 Analytics에 집계)
│                                                              │
│ Cloud Functions 2세대 (서울)        ◄── ③ Admin 권한(키 불필요)│
│  ├ 예약 실행  FN-01~05 (Cloud Scheduler)                     │
│  ├ 관리자 호출 ADM-01~07 (onCall, 관리자 권한 확인)           │
│  └ 웹 렌더링  WEB-01 공유 페이지 · sitemap.xml (onRequest)    │
│                                                              │
│ Firebase Hosting                                             │
│  ├ offhour.app       랜딩·약관·app-ads.txt·robots.txt (정적)  │
│  │                   /e/** → WEB-01 함수 (CDN 캐시)           │
│  └ admin.offhour.app 관리자 웹 (Next.js 정적, 검색 노출 차단) │
└──────┬───────────────────────────────────────────────────────┘
       │ ② 외부 데이터 수집 (함수에서만)
       ▼
  EXT-01 서울시 문화행사 · EXT-02 한눈에보는문화정보 ·
  EXT-03 네이버 검색 · EXT-04 카카오 로컬 ·
  EXT-05~07 코엑스·세텍·킨텍스 행사 일정 (공식 홈페이지)
```

**왜 Firebase 하나로 합쳤나 (v0.1의 Vercel 대비)**

| 기준 | 결과 |
|---|---|
| 비용 | Vercel 무료 요금제는 비상업용만 허용 → 광고 수익이 있는 오프아워는 Pro(월 $20 수준) 필요. Firebase는 종량제(Blaze)에서도 이 규모면 대부분 무료 구간 안 (8절) |
| 보안 | Cloud Functions는 같은 프로젝트 권한으로 Firestore에 접근 → **서비스 계정 키 파일을 어디에도 보관하지 않음** |
| 운영 | `firebase deploy` 한 번에 웹·함수·보안 규칙·색인 배포. 콘솔·청구서·로그가 한 곳 |
| AdMob | 같은 Google 계열이라 AdMob ↔ Firebase 연결로 광고 수익·노출을 Analytics에서 사용자 행동과 함께 분석 |
| 속도 | 함수·DB 모두 서울 리전 |

> Firebase 요금제는 처음부터 **Blaze(종량제)**를 씁니다. Cloud Functions 사용에 필요하며, 무료 한도는 무료 요금제(Spark)와 같고 넘은 만큼만 과금됩니다. **예산 알림을 반드시 설정**합니다 (8절).

**현재: 프로젝트 1개 `offhour-2026`** (Firestore 서울 `asia-northeast3`, 앱 ID `app.offhour`, 관리자 웹 앱 `offhour-admin`). 출시 전에 개발용 프로젝트를 따로 두는 것을 권장합니다(`offhour-dev` / 실서비스) — 그때 `flutterfire configure`로 두 설정 파일을 만들어 빌드 종류(flavor)별로 씁니다.

---

## 1. 결과 코드 규약

Firestore·Cloud Functions 호출 결과를 PRD의 상태 표기에 맞춥니다. Flutter에서는 `FirebaseException.code`를 아래 5가지로 바꾸는 공통 함수 `toResult()`를 씁니다.

| PRD 표기 | 결과 | Firestore 판단 | Cloud Functions 호출(onCall) 판단 |
|---|---|---|---|
| 200 | `OK` | 읽기 성공 | 성공 응답 |
| 201 | `CREATED` | 쓰기 성공 | 성공 응답 |
| 404 | `NOT_FOUND` | 문서 없음(`exists == false`) 또는 숨김·삭제 행사 읽기 거부(`permission-denied`) | `not-found` |
| 409 | `CONFLICT` | 이미 있는 문서를 만들려다 거부(`permission-denied`, 신고·프리미엄 신청) | `already-exists` |
| 4xx/5xx | `ERROR_NETWORK` / `ERROR_SERVER` | `unavailable`, `deadline-exceeded` → 네트워크 / 그 외 → 서버 | 같음 |

> Firestore는 인터넷이 끊기면 쓰기를 휴대폰에 쌓아 두었다가 연결되면 보냅니다. 따라서 **찜(API-011)은 오프라인에서도 성공 처리**합니다. 신고·제보·프리미엄 신청은 결과를 바로 알려줘야 하므로 10초 기다리고 넘으면 `ERROR_NETWORK`로 처리합니다.

---

## 2. 앱 API (Firebase 직접 호출)

### AUTH-01. 익명 로그인
| 항목 | 내용 |
|---|---|
| 방식 | `FirebaseAuth.instance.signInAnonymously()` |
| 호출 시점 | 앱 시작(`main`)에서 **기다리지 않고** 호출. 이미 로그인돼 있으면(`currentUser != null`) 호출하지 않음. 홈 데이터는 로그인 없이 읽으므로 첫 화면을 막지 않음 (architecture.md 4절) |
| 결과 | `uid` — 이후 모든 쓰기의 주인 |
| 실패 | 오프라인 첫 실행이면 실패 → 홈으로 그대로 진행, 연결되면 재시도. 로그인 전 찜 시도 시 "연결이 불안정해요. 다시 시도해 주세요" |
| 비고 | 앱을 지우면 UID가 사라짐 (userstory W-002에서 감수하기로 함) |

### API-001. 월 묶음 읽기 (홈 캘린더)
| 항목 | 내용 |
|---|---|
| 방식 | 문서 읽기 `calendars/{yyyy-mm}` |
| 입력 | 6주 달력이 걸치는 달 (최대 3개) |
| 출력 | `items[]` (행사 요약) — db.md 2-2 |
| 앱 처리 | 묶음을 합쳐 ID 기준 중복 제거 → 종류(LS-03)·지역(LS-02) 필터 → 날짜별 운영 중 개수 계산 |
| 오류 | 문서 없음 → 그 달 0건 / 네트워크 → 캐시가 있으면 캐시 표시, 없으면 에러 뷰 |
| 사용 화면 | SCR-003, SCR-004 |
| 읽기 비용 | 1~3 |

### API-002. 행사 상세
| 항목 | 내용 |
|---|---|
| 방식 | 문서 읽기 `events/{eventId}` |
| 오류 | 문서 없음 또는 숨김·삭제(`permission-denied`) → `NOT_FOUND` |
| 사용 화면 | SCR-014 |
| 읽기 비용 | 1 |

### API-003. 검색 `[Should]`
| 항목 | 내용 |
|---|---|
| 방식 | 조회 `events` where `searchTokens array-contains {첫 두 글자}` and `status == "published"` orderBy `endDate desc` limit 20 (다음 페이지 `startAfterDocument`) |
| 앱 처리 | `title+brand`에 검색어 전체가 들어간 것만 남김 → 진행 중 / 열릴 예정 / 끝났어요로 구분 |
| 출력 | 행사 목록 + `hasNext` (받은 문서가 20개면 true) |
| 사용 화면 | SCR-005 |
| 읽기 비용 | 최대 20 |

### API-004. 이번 주 추천 `[Should]`
| 항목 | 내용 |
|---|---|
| 방식 | 문서 읽기 `featured/{이번 주 월요일}` |
| 오류 | 없음·실패 → 구역 숨김 (오류 표시 안 함) |
| 사용 화면 | SCR-003 |
| 읽기 비용 | 1 |

### API-005. 리스트 보기 데이터 (v0.3: "이번 주 종료"를 대체)
| 항목 | 내용 |
|---|---|
| 방식 | **추가 호출 없음.** API-001로 받은 묶음에서 앱이 계산. 날짜 띠(오늘부터 2주)나 주말이 다음 달로 넘어가면 다음 달 묶음도 함께 씀(읽기 1 추가) |
| 고른 날 (C-11 날짜 띠, 저장 안 함) | 하루: 그날 운영 중 (기본 오늘, 오늘부터 2주 중 선택) / 주말: 다가오는 토·일 중 하루라도 운영 (오늘이 토요일이면 토·일, 일요일이면 오늘만). 칸마다 보이는 개수는 캘린더 날짜 수(`dayCountProvider`)와 같은 계산 (2026-12-14: 오늘·이번 주말·이번 주·이번 달 기간 칩을 대체) |
| 공통 조건 | `endDate ≥ 오늘` (끝난 행사 제외) + 종류 탭(팝업/전시, 저장 안 함, 기본 팝업)·지역(LS-02) 필터 |
| 정렬 (LS-14) | `ending`: `endDate` 오름차순 → 같으면 이름순 / `newest`: `startDate` 내림차순 → 같으면 `endDate` 오름차순 (기간 안에 시작 예정인 행사는 "n일 뒤 시작" 배지) |
| 사용 화면 | SCR-003 리스트 보기 |
| 읽기 비용 | 0 |

### API-006. 정보 오류 신고 `[Should]`
| 항목 | 내용 |
|---|---|
| 방식 | 문서 만들기 `reports/{eventId}_{uid}_{yyyymmdd}` |
| 입력 | `eventId`, `uid`, `reason`, `memo`(선택, 100자), `day`(yyyymmdd), `status="open"`, `createdAt` |
| 결과 | `CREATED` / 같은 날 이미 신고 → `CONFLICT` |
| 사용 화면 | SCR-015 |

### API-007. 행사 제보 `[Should]`
| 항목 | 내용 |
|---|---|
| 방식 | 문서 추가 `submissions` (자동 ID) |
| 입력 | `uid`, `title`(50자), `url`(http/https), `region`, `status="pending"`, `createdAt` |
| 후속 | 운영자가 등록하면 ADM-05가 제보자에게 푸시 |
| 사용 화면 | SCR-016 |

### API-008. 프리미엄 출시 알림 신청 `[Should]`
| 항목 | 내용 |
|---|---|
| 방식 | 문서 만들기 `premiumInterests/{uid}` |
| 결과 | `CREATED` / 이미 있음 → `CONFLICT` (둘 다 "신청 완료" 표시) |
| 사용 화면 | SCR-009 |

### API-009. 사용자 정보 갱신
| 항목 | 내용 |
|---|---|
| 방식 | 병합 쓰기 `users/{uid}` |
| 입력 | `platform`, `appVersion`, `lastSeenAt`, 첫 실행이면 `createdAt` |
| 호출 시점 | SCR-001, **하루 1번만** |

### API-010. 찜한 행사 최신 정보 비교
| 항목 | 내용 |
|---|---|
| 방식 | 찜한 행사마다 문서 읽기 `events/{eventId}` (동시에). 숨김·삭제는 보안 규칙이 거부 → "내려감". ⚠️ `documentId in [...]` 조회는 쓰지 않음: 규칙이 문서마다 따로 검사해서 찜 중 하나라도 숨김·삭제면 조회 전체가 거부됨 (에뮬레이터로 확인) |
| 앱 처리 | 결과에 없는 찜 → `changed="removed"` / 기간이 다르면 찜 기간 갱신 + `changed="period"` + 알림 재예약 / `syncedAt` 갱신 |
| 호출 시점 | SCR-006 진입 시 마지막 비교 후 1시간 경과, 당겨서 새로고침 |
| 읽기 비용 | 찜 개수만큼 |

### API-011. 찜 저장·해제·목록 (PRD의 "SAVES")
| 동작 | 방식 |
|---|---|
| 목록 (실시간) | `users/{uid}/saves` 구독 1개를 앱 전체가 공유 → 모든 화면 하트가 함께 바뀜 |
| 찜 | `users/{uid}/saves/{eventId}`에 요약 + `savedAt: serverTimestamp()` |
| 해제 | 같은 문서 삭제 |
| 되돌리기 | 삭제했던 데이터로 다시 쓰기 (`savedAt` 원래 값 유지) |
| 오프라인 | 휴대폰 캐시에 즉시 반영, 연결되면 자동 전송 → 항상 성공 처리 |
| 함께 하는 일 | 로컬 알림(NOTI-01) 예약·취소, `event_save` 분석 이벤트 |
| 사용 화면 | SCR-004, SCR-005, SCR-006, SCR-014 |

### PUSH-01. 푸시 토큰 등록 `[Should]`
| 항목 | 내용 |
|---|---|
| 방식 | 알림 권한이 허용돼 있을 때만 `FirebaseMessaging.register()` → `onRegistered`로 받은 FID를 `users/{uid}.fcmFid`에 저장 (firebase_messaging 17부터 `getToken`·`onTokenRefresh`는 지원 중단). 제보(API-007) 직후와, 앱을 켠 날 하루 한 번(LS-18, 첫 화면 뒤·로그인과 권한이 준비되면). iOS는 Firebase 콘솔에 APNs 인증 키가 있어야 등록됨 |
| 용도 | 개별 발송: 제보 등록 완료 알림(ADM-05), 관리자 개별 발송(ADM-10). 종료 3일 전 알림은 로컬 알림 |

### PUSH-02. 푸시 받기·누르기 (2026-12-14)
| 항목 | 내용 |
|---|---|
| 앱을 보고 있을 때 | `onMessage` → 받은 알림함(LS-15)에 넣고 앱 아래 배너("보기" → 열 화면). 휴대폰 알림은 띄우지 않음 |
| 백그라운드·꺼짐 | 휴대폰 알림은 운영체제가 띄움. `onBackgroundMessage`(별도 isolate)가 알림함 저장소에 기록 → 앱으로 돌아오면 `PushInboxNotifier`가 다시 읽어 바로 반영 (iOS는 `content-available`로 깨움) |
| 누르기 | 백그라운드: `onMessageOpenedApp`, 꺼짐: 첫 화면 뒤 `getInitialMessage` → 읽음으로 넣고 `data.link` 화면으로 (행사는 지금 화면 위에 push, 탭 화면은 go) |
| 열 수 있는 화면 | `/home`, `/my`, `/settings/notifications`, `/settings/inbox`, `/event/{id}` 만 (`shared/push-schema.ts` `PUSH_LINK_PATTERN` = 앱 `push_message.dart`). 그 밖은 무시. `link`가 없고 `eventId`가 있으면 행사 상세 (예전 제보 알림 호환) |
| 받은 알림 | 설정 > 받은 알림 (`/settings/inbox`): 최근 30건, 안 읽은 수, 모두 읽음 |

### PUSH-03. 토픽 구독 (2026-12-14)
| 토픽 | 누가 구독 | 내용 |
|---|---|---|
| `all` | 알림 권한이 허용된 모든 기기 | 서비스 공지만 (광고 금지) |
| `region-{지역 코드}` | "관심 지역 새 행사 알림"(LS-16, 기본 꺼짐)을 켠 기기. 관심 지역이 없으면 12개 모두 | 관심 지역 새 행사 소식. 광고성 정보 가능 (사전 동의) |

권한·관심 지역·LS-16이 바뀌면 구독해야 할 토픽을 다시 계산해(`pushTopicsProvider`), 지금 구독 중인 것(LS-17)과 다른 것만 구독·해지합니다. 실패한 토픽은 저장하지 않아 다음 실행 때 다시 시도합니다.

### RC-01. 원격 설정 (Firebase Remote Config)
앱 업데이트 없이 광고와 실험을 켜고 끄기 위해 씁니다. 스플래시에서 `fetchAndActivate()`를 **기다리지 않고** 요청하고, 이번 실행에는 지난번 받아 둔 값(없으면 기본값)을 씁니다.

| 키 | 타입 | 앱 기본값 | 설명 |
|---|---|---|---|
| `ads_enabled` | bool | **false** | 광고 전체 켜기. 출시 후 4주는 false로 기준 리텐션 측정 → 이후 true (blueprint 5-1) |
| `ads_day_list_native_position` | int | 6 | 날짜별 행사 목록에서 네이티브 광고가 들어갈 순서 (5개 이하면 맨 아래) |
| `ads_detail_banner_enabled` | bool | true | 행사 상세 배너 켜기 |
| `ads_search_native_enabled` | bool | false | 검색 결과 네이티브 광고 켜기 `[Should]` |
| `ads_list_native_first_position` | int | 6 | 리스트 보기 첫 네이티브 광고 자리 |
| `ads_list_native_interval` | int | 12 | 리스트 보기에서 첫 광고 이후 몇 개마다 광고 1개를 넣을지 |
| `home_default_view` | string | `"calendar"` | 홈 기본 보기 (`calendar`/`list`). 사용자가 직접 고른 적이 없을 때만 적용 → 기본 보기 A/B 실험용 (blueprint H1) |
| `att_prompt_min_launch` | int | 2 | iOS 추적 허용 질문을 보여줄 최소 실행 횟수 |
| `min_supported_version` | string | "1.0.0" | 이보다 낮은 앱은 업데이트 안내 (Could) |

> **광고 끔 대조군**: Remote Config 조건 "사용자 무작위 백분위 0~10%"에 `ads_enabled=false`를 주면, 광고를 안 보는 10% 사용자와 리텐션을 비교할 수 있습니다 (blueprint 7-2 가드레일 지표).

### 분석·오류 수집
| 항목 | 내용 |
|---|---|
| Firebase Analytics | `app_open`, `event_view`, `event_save`(매개변수 `view_mode`: calendar/list/search/detail), `notification_open`, `share_click`, `premium_view`, **`view_mode_change`**(바뀐 보기), **`list_filter_change`**(기간·정렬) + AdMob 연결 시 자동 수집되는 `ad_impression`(광고 수익 값 포함) |
| Firebase Crashlytics | 앱 오류 자동 수집. `toResult()`가 `ERROR_SERVER`를 만들 때도 기록 |

---

## 3. 광고 (Google AdMob)

### 3-1. 광고 단위 (모두 1차 업데이트, US-025·026)

> v0.3: 광고(US-025)는 첫 출시가 아니라 **1차 업데이트(출시 약 2주 뒤)**에 넣고, 꺼진 상태(`ads_enabled=false`)로 배포한 뒤 출시 4주 시점에 켭니다. 첫 출시 빌드에는 `google_mobile_ads`를 넣지 않습니다.

| ID | 위치 (화면) | 형식 | Flutter 구현 | 우선순위 |
|---|---|---|---|---|
| ADS-01 | 날짜별 행사 목록 (SCR-004) | **네이티브 광고** 1개, 목록 6번째 자리 | `NativeAd` + `NativeTemplateStyle`(템플릿 `small`) — iOS·Android 네이티브 코드 없이 사용 | Should (1차 업데이트) |
| ADS-02 | 행사 상세 (SCR-014) | **인라인 적응형 배너** 1개, 본문 맨 아래 (버튼들 아래) | `BannerAd` + `AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(화면 너비)` | Should (1차 업데이트) |
| ADS-03 | 검색 결과 (SCR-005) | 네이티브 광고 1개, 결과 6번째 자리 | ADS-01과 같은 위젯 | Should |
| ADS-04 | 홈 리스트 보기 (SCR-003) | 네이티브 광고, 6번째 자리 + 이후 12개마다 1개 (원격 설정으로 조정). 결과 5개 이하면 없음 | ADS-01과 같은 위젯. 광고 객체는 화면에 보일 때 요청하고 최대 3개까지만 동시에 유지 | Should (1차 업데이트) |

**광고를 넣지 않는 곳**: 스플래시, 온보딩, **홈 캘린더 보기**, **내 캘린더**, 설정, 시트·다이얼로그(날짜별 행사 목록 시트 제외), 알림. 캘린더 화면과 내 캘린더는 핵심 경험(찾기·다시 보기)이라 광고로 방해하지 않습니다.

**쓰지 않는 광고 형식 (MVP)**: 전면 광고, 앱 오프닝 광고, 보상형 광고. 화면 전체를 가려 리텐션을 해칠 위험이 커서 제외합니다. 광고 수익이 부족할 때 검토합니다.

광고 단위 ID는 AdMob 콘솔에서 iOS·Android 각각 발급합니다 (1차 업데이트: 날짜별 목록·리스트 보기는 같은 네이티브 단위를 써도 되지만, 성과 비교를 위해 위치별로 따로 발급 권장 → 3개 위치 × 2개 OS = 6개). 개발 빌드는 **Google 테스트 광고 단위 ID**만 씁니다.

### 3-2. 앱 시작 시 광고 준비 순서 (SCR-001)

```
1. UMP(User Messaging Platform) 동의 정보 갱신
   ConsentInformation.instance.requestConsentInfoUpdate(...)
   └ 한국 사용자는 보통 동의 메시지 대상이 아니지만, 해외 사용자·규정 변경에 대비해 항상 호출
2. 동의 메시지가 필요하면 표시 (loadAndShowConsentFormIfRequired)
3. canRequestAds() == true 이고 RC-01 ads_enabled == true 일 때만
   MobileAds.instance.initialize()  ← 기다리지 않음 (홈 진입을 막지 않음)
```

### 3-3. iOS 추적 허용 (ATT) 흐름

- 맞춤형 광고에 필요한 iOS 광고 식별자를 쓰려면 **앱 추적 투명성(ATT) 권한 질문**이 필요합니다.
- **첫 실행에서는 묻지 않습니다** (US-001 가입·질문 없이 시작). 실행 횟수가 `att_prompt_min_launch`(기본 2) 이상일 때, 홈이 보인 뒤 1회 묻습니다.
- 질문 전에 **UMP의 "IDFA 설명 메시지"**(AdMob 콘솔 > 개인 정보 보호 및 메시지에서 문구 작성)를 먼저 보여주고, 이어서 iOS 시스템 창이 뜹니다. 앱 안에 별도 화면을 만들 필요가 없습니다.
- **한 번 실행에 시스템 권한 질문은 1개만**: 같은 실행에서 알림 허용 안내(SCR-018)가 이미 나왔다면 ATT는 다음 실행으로 미룹니다.
- 거부해도 광고는 나옵니다 (맞춤형이 아닌 광고).

### 3-4. 광고 정책·품질 규칙

| 규칙 | 내용 |
|---|---|
| 광고 표시 | 네이티브 광고에는 반드시 "광고" 라벨 (템플릿에 포함). 행사 카드와 헷갈리지 않게 배경색을 다르게 |
| 실수 클릭 방지 | 광고와 버튼(찜·길찾기·공유) 사이 최소 16px 간격. 광고를 버튼 바로 옆에 두지 않음 |
| 빈자리 없음 | 광고를 못 받으면 그 자리를 **아예 접음** (빈 칸·로딩 표시 남기지 않음) |
| 미리 불러오기 | 화면에 들어오기 전에 요청하고, 화면을 떠나면 `dispose()`로 메모리 해제 |
| 자기 광고 클릭 금지 | 개발·운영자는 실서비스 광고를 누르지 않음 (계정 정지 사유). 테스트 기기 등록 |
| 콘텐츠 등급 | `RequestConfiguration(maxAdContentRating: MaxAdContentRating.t)` — 성인용 광고 차단 |
| 프리미엄 | 프리미엄이 출시되면 프리미엄 사용자는 광고 없음 (US-019 "광고 없이 보기") |

### 3-5. 출시 전 필수 설정

| 항목 | 내용 |
|---|---|
| `app-ads.txt` | `https://offhour.app/app-ads.txt`에 `google.com, pub-{게시자 ID}, DIRECT, f08c47fec0942fa0` 한 줄. Firebase Hosting `public/` 폴더에 둠. **앱스토어·플레이스토어 등록 정보의 "개발자 웹사이트"를 `https://offhour.app`으로** 적어야 AdMob이 확인함 |
| iOS `Info.plist` | `GADApplicationIdentifier`(AdMob 앱 ID), `NSUserTrackingUsageDescription`(추적 허용 설명 문구), `SKAdNetworkItems`(Google 안내 목록) |
| Android `AndroidManifest.xml` | `com.google.android.gms.ads.APPLICATION_ID` 메타데이터 |
| 스토어 개인정보 항목 | 플레이 콘솔: "광고 포함" 표시, 광고 ID 사용 신고, 데이터 보안 양식 / 앱스토어: 개인정보 라벨(식별자·사용 데이터 → 광고 목적) |
| 개인정보 처리방침 | AdMob(광고 식별자, 기기 정보) 수집·제3자 제공 내용 추가 (SCR-012, WEB-03) |
| AdMob ↔ Firebase 연결 | AdMob 콘솔에서 앱을 Firebase 프로젝트에 연결 → 광고 수익을 Analytics에서 확인 |
| 승인 | AdMob 앱 검토는 스토어에 앱이 게시된 뒤 진행됨. 승인 전에는 광고 노출이 제한될 수 있음 |

---

## 4. 웹 (Firebase Hosting + Cloud Functions)

| ID | 주소 (가칭 `offhour.app`) | 만드는 방법 | 내용 |
|---|---|---|---|
| WEB-01 | `/e/{eventId}` | Hosting → Cloud Function `ssrEvent`(서울)로 연결, 서버에서 HTML 생성. `Cache-Control: public, max-age=300, s-maxage=3600` 으로 CDN 캐시 | 공유·행사 페이지. 이미지·이름·기간·주소·운영 시간 + 앱 설치 버튼. 미리보기(OG) 태그, 구조화 데이터(JSON-LD). 종료된 행사는 "끝난 행사예요" + 같은 지역 진행 중 행사 링크. 없는 행사는 404 페이지. **구현**: `functions/src/web/share-page.ts`, 정적 파일 `web/share/`(Hosting target `share` = 기본 사이트 `offhour-2026.web.app`). 앱 설치 버튼은 "오프아워 앱 받기" 하나 → `/app?from=share`가 기기를 보고 iPhone·iPad는 App Store(`SITE.appStoreId` 6847169370), Android는 Google Play(설치 리퍼러 `utm_source`)로 302 이동, PC(iPadOS Safari 포함)는 두 스토어 버튼 페이지 (2026-12-18). `/app`은 CDN에 캐시하지 않음 (`private, no-store`, `Vary: User-Agent`). 인스타 프로필 링크로도 씀. 유니버설 링크(앱 바로 열기)는 도메인 구매 후 |
| WEB-07 | `/en/…`, `/ja/…`, `/zh-hans/…`, `/zh-hant/…` | Hosting → `ssrEvent`(`/{언어}/e/**`)·`ssrList`(그 밖) | **공유 사이트 다국어** (다국어 4단계, 2026-12-18). 한국어 주소는 그대로, 같은 페이지의 언어판. 화면 문구는 `functions/src/web/web-i18n.ts` 사전, 행사 제목·운영 시간은 행사 `i18n`(없으면 원문). `<html lang>`·`og:locale`·페이지마다 `hreflang`(5개 언어 + x-default=한국어), 사이트맵에 언어별 주소 모두. 외국어 페이지는 지도 버튼 Google 지도 먼저, 하단 법적 문서는 영문판(`legal/en`). 앱 공유 링크는 보내는 사람 앱 언어 주소(`AppLinks.eventShare`) |
| WEB-02 | `/`, `/popup`·`/exhibition`·`/fair`, `/{종류}/{지역}` | Hosting → Cloud Function `ssrList`(서울), CDN 1시간 캐시 | **검색 유입용 첫 화면·목록 페이지** (2026-12-18, docs/aso.md 5절). 월 묶음 `calendars/{이번 달·다음 달}` 2개만 읽어 지금 열린 곳(끝나는 날 순)·45일 안에 열릴 곳을 서버 HTML로. 제목 "성수 팝업스토어 일정 · 지금 열린 곳 (2026년 12월)", `ItemList`·`BreadcrumbList` 구조화 데이터, 종류·지역 바로가기로 내부 링크. 행사가 없는 목록은 `noindex`. 구현 `functions/src/web/list-page.ts`. (사전 신청 랜딩은 출시 후 쓰지 않음) |
| WEB-03 | `https://charlieoppa86.github.io/offhour/terms/`, `/privacy/`, `/sources/` | GitHub Pages (저장소 `legal/`, `.github/workflows/legal-pages.yml`) | 이용약관·개인정보 처리방침·데이터 출처 공개 주소 (스토어 심사 필수). 앱도 같은 주소를 앱 안 브라우저로 엶 |
| WEB-04 | 지금 `https://offhour-admin.web.app` (Hosting 사이트 `offhour-admin`, 대상 이름 `admin`) → 도메인 구입 후 `admin.offhour.app` 연결 | **Next.js 정적 내보내기**(`output: 'export'`) 결과를 Hosting 두 번째 사이트에 배포. Auth 승인 도메인에 `offhour-admin.web.app`·`offhour-admin.firebaseapp.com` 추가됨 | 관리자 웹 (4-2절, 5절). Google 로그인 + 관리자 권한 |
| WEB-05 | `/sitemap.xml` | WEB-02와 같은 함수 `ssrList`, CDN 1시간 캐시 | 첫 화면, 행사가 있는 종류·지역 목록, 지금·곧 열리는 행사 페이지 (2026-12-18). `web/share/robots.txt`에 주소를 적음 |
| WEB-06 | `/robots.txt`, `/app-ads.txt` | 정적 파일 | 검색 로봇 규칙, AdMob 판매자 확인 |

> **웹은 Flutter web으로 만들지 않습니다.** 공개 웹은 검색엔진과 카카오톡이 내용을 읽어야 해서 서버 생성·정적 HTML로 만듭니다. 관리자 웹은 복사·붙여넣기가 많은 입력 작업이라 일반 웹 입력창(한글 입력, 붙여넣기, 자동완성)이 자연스러운 Next.js로 만듭니다 (4-2절).

**`firebase.json` 예시**

```json
{
  "hosting": [
    {
      "target": "web",
      "public": "web/public",
      "cleanUrls": true,
      "rewrites": [
        { "source": "/e/**",        "function": { "functionId": "ssrEvent", "region": "asia-northeast3" } },
        { "source": "/sitemap.xml", "function": { "functionId": "sitemap",  "region": "asia-northeast3" } }
      ]
    },
    {
      "target": "admin",
      "public": "admin/out",
      "cleanUrls": true,
      "headers": [{ "source": "**", "headers": [{ "key": "X-Robots-Tag", "value": "noindex, nofollow" }] }]
    }
  ],
  "functions": [{ "source": "functions", "runtime": "nodejs22" }],
  "firestore": { "rules": "firestore.rules", "indexes": "firestore.indexes.json" }
}
```

> Hosting 주소를 서울 리전 함수로 연결하는 설정(`region`)은 배포 전에 에뮬레이터·스테이징으로 꼭 확인합니다 `[확인 필요]`.
> 관리자 사이트는 Next.js가 페이지마다 HTML 파일을 만들므로 `index.html`로 몰아 보내는 설정(`rewrites`)을 쓰지 않고 `cleanUrls`로 `/events` → `events.html`을 연결합니다.

### 4-2. 관리자 웹 (WEB-04)

| 항목 | 결정 |
|---|---|
| 만드는 방법 | **Next.js (App Router) + TypeScript**, `output: 'export'`로 정적 파일만 만들어 Firebase Hosting에 올림. 서버 기능(서버 렌더링, API 라우트, 서버 액션)은 쓰지 않음 → Vercel·Node 서버 불필요, 추가 비용 없음 |
| 왜 Next.js인가 | ① 입력 작업이 중심(팝업 1건 5분, 블로그·인스타에서 복사·붙여넣기)이라 일반 웹 입력창이 유리 ② 표·폼 라이브러리가 풍부 ③ Cloud Functions와 같은 TypeScript라 **입력 검증 스키마를 함께 씀** ④ 휴대폰 브라우저 첫 로딩이 가벼움 |
| 로그인 | **Google 로그인 하나만** (Firebase Auth `signInWithPopup`). 이메일 로그인은 구글 계정이 없는 운영자가 생길 때 추가하고, 그때도 스스로 가입은 끄고 콘솔에서 계정을 만듦 |
| 권한 | 로그인과 권한은 별개. `admin: true` 사용자 지정 클레임이 있어야 함 (5-2 "관리자 계정 만들기"). 화면은 `getIdTokenResult()`로 클레임이 없으면 "권한 없음" 화면만 보여주고, **실제 차단은 Cloud Functions와 보안 규칙**이 함 (페이지 코드는 공개돼도 됨) |
| 데이터 쓰기 | 행사 등록·수정·숨김은 **반드시 ADM-01·02 함수로만** (월 묶음 `calendars` 재생성이 함수 안에 있음). Firebase 콘솔에서 `events`를 직접 고치지 않음. 팝업 후보·박람회 후보·신고(ADM-03·11·04)만 Firestore 직접 읽기·쓰기 |
| 주소 | 동적 경로(`/events/[id]`)는 정적 내보내기에서 미리 만들 수 없으므로 **검색 매개변수**를 씀: `/events`, `/events/edit?id={eventId}`, `/events/new`, `/candidates`, `/fair-candidates`, `/reports`, `/submissions`, `/feedback`, `/featured` |
| 휴대폰 대응 | 반응형. 넓은 화면은 목록 + 편집 패널, 좁은 화면은 목록 → 편집 순서. 휴대폰 "홈 화면에 추가"로 앱처럼 사용. 휴대폰 우선 기능: 행사 숨김·종료 처리, 날짜·운영 시간 빠른 수정 |
| 공통 값 | 지역 코드 12개 등은 저장소 루트 `shared/regions.json` 하나에 두고 앱(Dart)·관리자 웹·Cloud Functions(TS)가 함께 읽음. 입력 검증 스키마(zod)는 `functions`와 `admin`이 공유 |
| 검색 차단 | `X-Robots-Tag: noindex, nofollow` 헤더 (위 `firebase.json`) + `robots.txt`에서 전체 차단 |
| 보호 | App Check(reCAPTCHA Enterprise) 적용 (7절) |
| 배포 | `cd admin && npm run build` → `firebase deploy --only hosting:admin` |

**저장소 구조**

```
offhour_app/
  lib/         사용자 앱 (Flutter)
  admin/       관리자 웹 (Next.js, 정적 내보내기 → admin/out)
  functions/   Cloud Functions (TypeScript)
  web/public/  공개 웹 정적 파일 (랜딩·약관·robots.txt·app-ads.txt)
  shared/      앱·웹·함수 공통 값 (regions.json 등)
```

### 4-1. SEO 점검표

**MVP (출시 전 필수)**

| # | 항목 | 적용 위치 |
|---|---|---|
| 1 | 공개 페이지는 **서버 생성 HTML 또는 정적 HTML** (본문이 HTML에 들어 있어야 함) | WEB-01, 02, 03 |
| 2 | 페이지별 고유 `<title>`·`<meta name="description">`. 예: "○○ 성수 팝업스토어 (12.1~12.20) \| 오프아워" | WEB-01, 02 |
| 3 | 미리보기 태그: `og:title`, `og:description`, `og:image`(1200×630 권장), `og:url`, `og:type`. 카카오톡 미리보기도 이 태그 사용 | WEB-01, 02 |
| 4 | `<html lang="ko">`, `<link rel="canonical">`, https, 도메인 하나로 통일 (`www` 쓰지 않음) | 전체 |
| 5 | 구조화 데이터 JSON-LD `Event`: `name`, `startDate`, `endDate`, `eventStatus`, `eventAttendanceMode`(오프라인), `location`(`Place` + 주소), `image`, `organizer` | WEB-01 |
| 6 | `sitemap.xml` (공개 행사 + 랜딩), `robots.txt`에 sitemap 주소 표기, 관리자 사이트는 `noindex` + 검색 차단 | WEB-05, 06, 04 |
| 7 | **네이버 서치어드바이저**와 **구글 서치 콘솔**에 사이트 등록 + sitemap 제출 (한국은 네이버 비중이 커서 필수) | 운영 |
| 8 | 종료된 행사 페이지는 지우지 않고 "끝난 행사예요" + 같은 지역 진행 중 행사 링크 (사라진 페이지·404 줄이기). 숨김·삭제 행사는 404 | WEB-01 |
| 9 | iOS 스마트 앱 배너 `<meta name="apple-itunes-app" content="app-id=...">`, 안드로이드는 설치 버튼 | WEB-01, 02 |
| 10 | 빠른 로딩: 서버 HTML + CDN 캐시, 이미지 `width`·`height` 지정, `loading="lazy"`(첫 이미지 제외) | WEB-01 |

**다음 단계 (효과 큼, Could)**: 지역별·월별 목록 페이지(`/seongsu`, `/popup/2026-12`)로 "성수 팝업", "12월 서울 전시" 같은 검색어 직접 공략. blueprint 5-3의 "무료 획득 채널 필수" 결론과 맞닿아 있습니다.

---

## 5. 서버 함수 (Cloud Functions 2세대, `asia-northeast3`)

공통: TypeScript, Firebase Admin SDK(키 파일 없이 프로젝트 권한 사용), 외부 API 키는 **Secret Manager**(`defineSecret`)에 보관.

### 5-1. 예약 실행 (Cloud Scheduler) — 5개

| ID | 함수 이름 | 일정 (Asia/Seoul) | 하는 일 |
|---|---|---|---|
| FN-01 | `collectExhibitions` | 매일 05:00 | EXT-01·02에서 서울 전시 수집 → 12개 지역만 → `events/{source}_{sourceId}`에 저장(새로 만들기·갱신) → `months`·`searchTokens` 계산 → **마지막에 바뀐 달의 월 묶음을 한 번에 다시 만듦**. 코드 `functions/src/jobs/` (EXT-01 `seoul-events.ts`, EXT-02 `culture-events.ts`, 중복 판정 `dedupe.ts`) |
| FN-02 | `collectPopupCandidates` | 매일 08:00 (2026-12-26 변경, 예전엔 월·목요일 07:00) | 12개 지역 × "팝업"·"팝업스토어" + "더현대서울 팝업"·"IFC몰 팝업" = 검색어 26개로 EXT-03 블로그·뉴스 최신순 조회(검색어·종류마다 최대 300건) → 최근 14일 글 중 제목에 "팝업"과 그 지역 이름(별칭 포함, 예: 송파=잠실·롯데월드)이 있고 끝난 팝업(성료·종료) 기사가 아닌 것만 → 같은 링크·같은 제목은 하나만 → 제목·링크·게시일과 **검색 요약에서 뽑은 사실 정보**(기간·도로명 주소·운영 시간, 요약 문장은 저장 안 함)를 `popupCandidates`에 저장(이미 있는 링크는 그대로) → **같은 팝업 글끼리 `popupGroups`로 묶음**(팝업명 단어 + 주소·기간 기준, 2026-12-30, db.md 2-13, 최근 45일 묶음과 **기간과 상관없이 운영자가 삭제한 묶음**에 맞으면 거기에 붙고 이미 처리한 묶음이면 그 상태를 따름 → 삭제한 팝업은 새 글이 나와도 다시 올라오지 않음, 2026-12-18. 모음글 "팝업 10곳 총정리"는 `expired`로 저장해 목록에 올리지 않음, 2027-01-02) → 처리 없이 마지막 글 후 28일 지난 묶음은 `expired`. 코드 `functions/src/jobs/collect-popup-candidates.ts`·`popup-facts.ts`·`popup-groups.ts`. 첫 실행(2026-12-14): 호출 103회, 2주 글 9,096건 → 후보 846건 → 묶음 321개(측정) |
| FN-04 | `rankPopular` | 1시간마다 | 인기 순위 `rankings/popular` 다시 계산 (db.md 2-14). 이번 달·다음 달 월 묶음의 끝나지 않은 행사별 찜 수(count 집계) → 상위 10개 덮어쓰기. 같은 결과라 실행 기록 없음 |
| FN-06 | `translateEvents` | 매시간 15분 | 행사 정보 번역 (다국어 2단계, 2026-12-18). `needsTranslation=true` 행사 최대 300건을 Google Cloud Translation v2(기계 번역, 함수 서비스 계정 권한, API 키 없음)로 영어·일본어·중국어 간체(zh-CN)·번체(zh-TW) 번역 → `i18n` 저장, 검색어(`searchTokens`)에 번역 제목 추가, 바뀐 달 월 묶음 다시 만듦. 관리자가 고친 언어(`i18nManual`)는 그대로. 언어마다 한 번에 묶어 호출. 비용: 월 50만 자 무료(기존 127건 일괄 번역 약 1.9만 자). ADM-01은 저장하면서 바로 번역(실패하면 표시만 남겨 FN-06이 다시). 기존 행사 표시: `scripts/translate-backfill.mjs`. 코드 `functions/src/lib/translate.ts`·`jobs/translate-events.ts` |
| FN-05 | `collectFairCandidates` | 매주 월·목요일 07:30 (목요일은 2026-12-18 추가) | 박람회 후보 수집 (2026-12-16, db.md 2-15). EXT-05~07 코엑스·세텍·킨텍스 공식 일정에서 오늘~180일 행사 → `fairCandidates/{전시장}_{번호}` (`status: new`). 코엑스는 Exhibition·Pop-up/Event 분류만(Convention은 학회·설명회라 뺌). **새 후보만** 상세 페이지를 읽어 관람 시간·입장료·주최·홈페이지 저장 (담당자 이름·연락처는 읽지 않음). 제목·분류 단어로 첫 분류(`audience`: b2c / b2b / seminar / education / career / other, 단서 `hints`, 2026-12-16) → 운영자가 ADM-11에서 고치거나 최종 판단. 처리 안 한 후보는 목록 값 갱신(운영자가 고친 분류는 유지), 처리한 후보는 그대로, 삭제한 후보와 전시장·시작일·행사명(띄어쓰기·기호 무시)이 같은 행사는 번호가 바뀌어도 새로 만들지 않음(2026-12-18), 끝난 `new`는 `expired`. 요청 사이 1초, 전시장 하나가 실패해도 나머지 계속. 2026-12-16 실측: 첫 실행 요청 79번·78초·후보 67건, 다음 실행은 목록 12번 |
| FN-03 | `nightlyMaintenance` | 매일 04:00 | ① 지난달·이번 달·다음 2달 월 묶음 다시 만들기(안전망) ② db.md 8절 수명 규칙 적용 |

```typescript
// functions/src/jobs/collectExhibitions.ts (형태 예시)
export const collectExhibitions = onSchedule(
  { schedule: "0 5 * * *", timeZone: "Asia/Seoul", region: "asia-northeast3",
    secrets: [SEOUL_OPENAPI_KEY, DATA_GO_KR_KEY, KAKAO_REST_KEY],
    retryCount: 1, timeoutSeconds: 540, memory: "512MiB" },
  async (event) => { /* jobRuns/{event.jobName}_{scheduleTime} 기록 → 중복 실행이면 건너뜀 */ }
);
```

- 같은 실행이 두 번 처리되지 않도록 `jobRuns/{함수이름}_{예정시각}`을 먼저 만들고, 이미 있으면 건너뜁니다 (db.md 2-10).
- **월 묶음은 Firestore 트리거로 자동 재생성하지 않습니다.** FN-01이 행사 100건을 쓰면 트리거가 100번 돌며 매번 한 달치를 다시 읽어 읽기 비용이 커지기 때문입니다. 대신 FN-01 끝, 관리자 작업(ADM-01·02) 직후, FN-03 안전망에서 같은 코드(`rebuildCalendars(months)`)를 직접 부릅니다.
- 수동 실행: Google Cloud 콘솔 > Cloud Scheduler > "강제 실행", 또는 로컬 에뮬레이터.

**FN-01 세부 규칙** (`functions/src/jobs/collect-exhibitions.ts`)
- 두 출처(EXT-01 → EXT-02 순서)를 받음. 한 출처가 실패해도 다른 출처는 처리하고, 둘 다 실패하면 실패로 기록. `DATA_GO_KR_KEY`가 비어 있으면 EXT-02는 건너뜀.
- 지난 행사(`endDate < 오늘`)와 ID·날짜가 없는 행은 건너뜀. 행사명은 80자로 자름. 기관명 "기타"는 `brand`로 쓰지 않음. EXT-01 `officialUrl`은 `ORG_LINK`, 없으면 문화포털 링크. EXT-02 `officialUrl`·포스터·주소는 상세(`detail2`)에서.
- **같은 전시는 하나만**: 두 출처는 ID 체계가 달라 제목 키(앞 `[기관명]` 떼고 한글·영문·숫자만)와 구로 맞춤 — 키가 같거나, 8자 이상인 쪽이 다른 쪽에 포함되면 같은 전시. 아직 안 끝난 기존 행사(수동 등록 포함)와 같으면 건너뜀, 자기 문서가 이미 있으면 유지. 이번 실행 안에서는 서울시가 먼저.
- EXT-02 상세는 12개 지역 규칙이 있는 구(또는 구를 모르는 행)에서 새 행사이거나 좌표가 바뀐 경우만 부름. 그 외에는 저장된 링크·포스터 유지.
- 지역: 12개 지역 규칙이 없는 구는 카카오를 부르지 않고 제외 → 좌표가 예전과 같으면 저장된 지역·주소 재사용 → 카카오 `coord2regioncode`로 동 → `regionFromArea`, `coord2address`로 주소 `"도로명 주소 (장소명)"` → 카카오를 못 쓰면 구 전체 지역(용산·송파·종로)만 저장하고 나머지는 `unresolved`로 다음 실행에 재시도. 카카오 없이 저장한 주소는 원본 주소가 있으면 `"서울 {원본 주소} ({장소명})"`(EXT-02 상세), 없으면 `"서울 {구} {장소명}"`.
- **운영자가 정한 것은 지킴**: `status`는 처음 만들 때만 `published`(숨김·삭제한 행사는 다시 공개하지 않음). `updatedBy`가 이 작업이 아니면(관리자 웹에서 고친 행사) 덮어쓰지 않음.
- 바뀐 것이 없으면 쓰지 않음(`updatedAt`·월 묶음 그대로). 결과 건수 `{sources: {seoul_api: 받은 건수 또는 오류, culture_api: …}, created, updated, unchanged, skipped: {ended, outside, unresolved, duplicate, not-seoul, edited-by-admin, …}, kakaoCalls, detailCalls, months}`는 `jobRuns`에 기록.
- 실패한 실행(`jobRuns.error`)은 재시도(retryCount 1)를 허용하고, 성공했거나 처리 중인 실행은 건너뜀.

### 5-2. 관리자 호출 (onCall) — 관리자 웹(WEB-04)이 부름

모든 함수는 `request.auth.token.admin === true`를 확인하고, 아니면 `permission-denied`.

| ID | 함수 이름 | 하는 일 | DB 변화 |
|---|---|---|---|
| ADM-01 | `adminSaveEvent` | 행사 등록·수정. 입력 검증(기간, 지역 코드, URL) → `months`·`searchTokens` 계산 → EXT-04로 좌표·지역 확인 → 저장 → 월 묶음 재생성. 결과 `{eventId, geo: ok / not-found / failed / no-key / unchanged, suggestedRegion?}` — 좌표 변환이 실패해도 저장은 하고, 지역은 관리자가 고른 값을 쓰되 주소상 지역이 다르면 `suggestedRegion`(12개 밖이면 `null`)으로 알림. 주소·지역이 그대로이고 `geo`가 있으면 다시 부르지 않음 | `events`, `calendars` | 번역(다국어 2단계): 요청에 `i18n`(고친 언어만)을 보내면 그 언어는 `i18nManual`(직접 고침), 제목을 비우면 다시 자동 번역. 저장하면서 나머지 언어를 바로 번역
| ADM-02 | `adminSetEventStatus` | 숨김·삭제·복구 | `events.status`, `calendars` |
| ADM-03 | (함수 없음) | 팝업 후보 **묶음** 목록·상태 변경은 관리자 웹이 Firestore를 **직접** 읽고 씀 (보안 규칙: 관리자는 `status`·`reviewedAt`·`eventId`만, 처리 전 묶음은 분류 `genre`·`genreManual`도). 화면 `/candidates`: 분류 탭(전체 / 패션/뷰티 / F&B / 엔터테인먼트 / 리빙 / IT/테크 / 기타, 2026-12-16)·지역 고르기, 글 많은 순(글에서 찾은 끝나는 날이 지난 묶음은 빼고, 2026-12-16), 묶음마다 분류 고르기·분류 단서, 묶음마다 대표 제목·글 수·"글에서 찾은 정보"(기간·주소·운영 시간과 그 값을 말한 글 수)·비슷한 후보(2026-12-30)·펼쳐 보는 글 링크. "등록"(새 탭, 2026-12-18) → `/events/new?group=` (글에서 찾은 정보로 폼을 **미리 채움**: 행사명·브랜드 초안(`shared/popup-draft.ts`, 따옴표 안 이름 → "팝업" 앞 낱말 최대 5개 → 묶음 핵심 낱말. "팝업스토어"는 붙이지 않고, 기사 머리 회사명이 있으면 앞에 붙여 넉넉하게: "SAMG엔터 메탈카드봇"), 가장 많이 나온 기간·주소·운영 시간, 기사가 있으면 출처 "언론 보도", 대표 이미지는 ADM-09로 자동. 운영자가 확인·수정 후 저장 (2026-12-14 변경). 저장하면 묶음과 글 모두 `registered` + `eventId`), "이미 있음" → `duplicate`, "팝업 아님" → `rejected`, "삭제" → `deleted`(문서는 남겨 다시 수집되지 않음, 2026-12-16), 보이는 묶음 한꺼번에 `rejected`. 등록을 마치면 목록 탭에 알려(BroadcastChannel, `admin/src/lib/registered-channel.ts`) 목록을 다시 읽고 안내, 등록 탭은 닫힘(닫을 수 없으면 `/candidates`로) | `popupGroups`, `popupCandidates` |
| ADM-04 | (함수 없음) | 신고 목록·처리도 직접. 같은 행사 신고를 묶어 보여 주고 한 번에 처리(`writeBatch`): "고쳤어요"=`resolved`, "문제없음"=`rejected` + `resolvedAt`. 첫 신고 후 24시간 지나면 빨간 표시 | `reports` |
| ADM-05 | `adminResolveSubmission` | 제보 처리 (`{submissionId, status: registered, eventId}` 또는 `{submissionId, status: rejected}`, `shared/event-schema.ts`). 대기 제보만 처리(트랜잭션), 등록됨은 공개 행사만 연결. 제보자 `fcmFid`로 FCM 푸시 "제보하신 {행사명}이(가) 등록됐어요"(`users.lang`이 외국어면 그 언어 문구, 다국어 3단계)(`data.link` = 그 행사, 누르면 상세) → `notifiedAt`. 결과 `push: sent / no-device / failed` (푸시 실패해도 처리는 완료) | `submissions`, `users` |
| ADM-10 | `adminSendPush` | 푸시 보내기 (2026-12-14, 화면 `/push`). `{target: {kind: topic, topic: all \| region-*} \| {kind: user, uid}, title(40자), body(120자), link?, ad?}` (`shared/push-schema.ts`). 개별은 `users/{uid}.fcmFid`로 (없으면 `no-device`, 무효면 지우고 `stale`). **광고성**(`ad`)은 지역 토픽에만, 제목 앞 "(광고)"·내용 끝 수신 거부 방법을 붙이고 서울 21시~8시에는 거절 (정보통신망법 제50조). Android 채널 `news`, iOS `content-available`. 결과 `{result: sent, messageId, languages?} \| no-device \| stale`. **다국어 (3단계, 2026-12-18)**: `translate`(기본 true)면 토픽 발송 때 한국어는 그 토픽, 외국어 사용자 토픽(`all-en`·`region-seongsu-ja` 등, 앱은 앱 언어 토픽만 구독)에는 Cloud Translation으로 번역해 보냄(광고 표시·수신 거부 문구도 그 언어). 개별 발송은 `users.lang`으로 번역 | `users`(무효 주소 삭제) |
| ADM-06 | `adminSetFeatured` | 주간 추천 최대 3개 지정 (행사 요약 복사), 광고 여부 | `featured` |
| ADM-11 | (함수 없음) | 박람회 후보 목록·상태 변경 (2026-12-16). 관리자 웹이 `fairCandidates`를 **직접** 읽고 씀 (규칙: 관리자는 `status`·`reviewedAt`·`eventId`만, `registered`·`rejected`·`duplicate`·`deleted`. 처리 전 후보는 분류 `audience`·`audienceManual`도). 화면 `/fair-candidates`: 분류 탭(B2C / B2B / 세미나/학회 / 교육 / 취/창업 / 기타, 2026-12-16)·전시장 고르기, 끝나지 않은 후보만 읽어(`status` + `endDate` 색인) 빨리 시작하는 순. 후보마다 분류 고르기·포스터·전시장·관·기간·관람 시간·입장료·주최·분류 단서, 전시장 페이지·홈페이지 링크. "등록"(새 탭, 2026-12-18) → `/events/new?fair=` (종류 박람회, 전시장 지역·주소 `shared/fair-venues.ts`, 기간·관람 시간, 주최는 "브랜드·주최", 공식 링크는 행사 홈페이지(없으면 전시장 페이지), 출처 "코엑스 행사일정" 등, 대표 이미지는 전시장 포스터를 ADM-09로 복사. 저장하면 후보 `registered` + `eventId`), "이미 있음" → `duplicate`, "박람회 아님" → `rejected`, "삭제" → `deleted`, B2C 밖의 탭에서 보이는 후보 한꺼번에 `rejected`. 등록을 마치면 목록 탭에 알려 목록을 다시 읽고 안내, 등록 탭은 닫힘(닫을 수 없으면 `/fair-candidates`로). **킨텍스(고양)는 앱 지역 목록에 없어 등록 버튼 대신 안내만** | `fairCandidates` |
| ADM-09 | `adminPrepareImage` | 대표 이미지 준비 (2026-12-14). 어떤 이미지든 Storage `event-images/`에 복사해 토큰 주소를 돌려줌: `{kind: upload, type, data(base64, 5MB 이하)}` / `{kind: url, url}`(이미지 주소면 그 이미지, 웹페이지면 og:image·twitter:image·아이콘 순) / `{kind: group, groupId, again?}`("{브랜드 또는 행사명} 로고" 네이버 이미지 검색 → 묶음 안 **뉴스 기사**의 og:image. 블로그 사진은 개인 저작물이라 쓰지 않음. 결과는 묶음 `draftImage`에 저장). 서버가 남의 주소를 여는 것이라 사설·내부 IP는 리디렉션마다 막고, 10초·5MB 제한, 8KB 미만(아이콘)은 버림. 저장 전에 가로 1080px·세로 2160px 안으로 줄이고 불투명하면 JPEG(품질 82), 투명하면 색 수를 줄인 PNG로 저장(`functions/src/lib/image-optimize.ts`, 2026-12-16). 결과 `{imageUrl \| null, from, via, searchError}` | `popupGroups`, Storage |
| ADM-08 | (함수 없음) | 피드백 보기도 직접. 화면 `/feedback`: 최신순 300건, "안 읽음"·"전체" 탭, 글·보낸 시각·기기·앱 버전·익명 UID 표시, "읽음"/"안 읽음으로" 토글(`readAt`만 바꿈, 지우기 없음). 메일로 보내지 않음 (2026-12-14 결정) | `feedback` |
| ADM-07 | `adminWeeklyStats` | 주간 지표: 주간 찜 수(NSM), 출처별 행사 수, 후보→등록 비율, 신고·제보 수, 프리미엄 신청 수 (Firestore `count()` 집계) | 읽기만 |

**관리자 계정 만들기**: 운영자가 관리자 웹에 Google로 한 번 로그인 → 개발자가 Admin SDK 스크립트로 그 UID에 `admin: true` 사용자 지정 클레임을 설정.

### 5-3. 웹용 함수 (onRequest)

| ID | 함수 이름 | 내용 |
|---|---|---|
| WEB-01 | `ssrEvent` | `events/{id}` 읽어 HTML 생성 (4절). `maxInstances: 10`으로 과다 실행 방지 |
| WEB-05 | `sitemap` | `status == "published"` 행사 ID·`updatedAt`으로 sitemap 생성 |
| WEB-02 | `joinWaitlist` (onCall) | 랜딩 사전 신청 저장 (`waitlist`). App Check로 자동화 스팸 차단 |

---

## 6. 외부 API

| ID | 이름 | 쓰는 곳 | 비밀 값 (Secret Manager) | 확인할 것 |
|---|---|---|---|---|
| EXT-01 | 서울시 문화행사 정보 (`culturalEventInfo`) | FN-01 | `SEOUL_OPENAPI_KEY` | 확인됨(2026-12-13): 한 번에 최대 1,000건, 분류 `전시/미술`을 경로로 걸러 받음(약 340건 → 1회 호출). 주소 칸이 없고 `PLACE`(장소명)·`GUNAME`(구)·`LAT`/`LOT`(좌표)·`PRO_TIME`(운영 시간)이 옴. 원본 ID가 없어 `HMPG_ADDR`의 `cultcode`를 `sourceId`로 씀. `MAIN_IMG`(`thumb=Y`)는 750×1000. 오류 응답은 JSON을 요청해도 XML로 올 수 있음. 호출 한도 `[확인 필요]` |
| EXT-02 | 한눈에보는문화정보 조회서비스 (한국문화정보원, 공공데이터포털 15138937) | FN-01 | `DATA_GO_KR_KEY` (Decoding 키) | 공식 가이드(2024-12)로 확인: `https://apis.data.go.kr/B553457/cultureinfo/realm2`(가이드의 `cultrueinfo`는 오타 — 2026-12-14 주소 확인) `realmCode=D000`(전시)·`sido=서울`, `numOfrows` 최대 100. **XML만**. 목록 칸 `seq·title·startDate·endDate(YYYYMMDD)·place·area·sigungu·thumbnail·gpsX(경도)·gpsY(위도)`, 상세 `detail2?seq=` 칸 `placeAddr·url·imgUrl·price·phone`. 오류는 `resultCode`(정상 `00`) 또는 포털 게이트웨이 `returnReasonCode`. 초당 30건. 실제 키로 확인(2026-12-14): `from`/`to` 없이 서울 전시 101건, 모두 진행 중. 제목에 엔티티가 두 번 적혀 옴(`&amp;lt;`) → 한 번 더 풂(`functions/src/lib/html.ts`, EXT-01 제목의 `&ldquo;` 등도 같이). 썸네일 `http://www.culture.go.kr/…`는 https로 바꿔도 열림. "온라인" 전시는 건너뜀. 하루 호출 한도 `[확인 필요]` |
| EXT-03 | 네이버 검색 API (블로그·뉴스) — **NAVER Cloud API HUB** (2026-06 이관, developers.naver.com 키는 못 씀) | FN-02 | `NAVER_CLIENT_ID`, `NAVER_CLIENT_SECRET` (API HUB Application 인증 정보) | 확인됨(2026-12-14): `https://naverapihub.apigw.ntruss.com/search/v1/{blog,news}`, 헤더 `X-NCP-APIGW-API-KEY-ID`·`X-NCP-APIGW-API-KEY`, `display` 최대 100·`start` 최대 1000·`sort=date`. 블로그 `postdate`(YYYYMMDD), 뉴스 `pubDate`(RFC 822)·`originallink`. 제목에 `<b>` 강조가 옴. 한도 하루 25,000회(월 775,000), 한시 무료. 코드 `functions/src/lib/naver.ts`. 약관: 운영자 확인 완료(2026-12-14) — 결과 저장 문제없음. 요약(`description`)은 사실 정보만 뽑고 저장하지 않음 |
| EXT-04 | 카카오 로컬 API (주소→좌표·행정구역) | FN-01, ADM-01 | `KAKAO_REST_KEY` (Secret Manager) | 주소 검색 → (층·괄호 뗀 주소) → 키워드 검색 → `coord2regioncode`로 법정·행정동. 코드 `functions/src/lib/kakao.ts`. 호출 한도 `[확인 필요]` |
| EXT-05 | 코엑스 행사일정 (`coex.co.kr/event/full-schedules/`, 상세 `/exhibitions/{slug}/`) | FN-05 | 없음 (공개 페이지) | 2026-12-16 확인: 공개 API 없음(WordPress REST에 전시 미노출) → HTML. GET `search_type`(8 Exhibition·9 Convention·10 Pop-up/Event)·`search_start_date`·`search_end_date`(YYYY.MM.DD)·`var_page`, 쪽당 12건. robots.txt는 /wp-admin/만 막음. 홈페이지 원문 데이터에 오기가 있을 수 있음(예: 2027 행사 기간이 2026으로 적힘) → 운영자 확인 |
| EXT-06 | 세텍 전시일정 (`setec.or.kr/front/schedule/list.do`, 상세 `view.do?sIdx=`) | FN-05 | 없음 | 2026-12-16 확인: 목록 `pageIndex`, 쪽당 12건, 다가오는 행사부터 약 1년치. 상세에 시간·주최·홈페이지·입장료("미정"은 비움). 담당자·이메일은 HTML 주석 안에 있어 읽지 않음. 서울 열린데이터광장 파일(OA-2692)은 갱신이 느려 쓰지 않음 |
| EXT-07 | 킨텍스 행사일정 (`kintex.com/web/ko/event/list.do`, 상세 `view.do?seq=`) | FN-05 | 없음 | 2026-12-16 확인: GET `searchStartDt`·`searchEndDt`(YYYY-MM-DD)·`pageUnit`·`pageIndex`. robots.txt 전체 허용. **홈페이지에는 한두 달 뒤 행사까지만 올라옴**(2026-12-16 기준 2027-01까지 6건). 경기데이터드림 Open API(인증키 필요)도 있으나 같은 출처라 쓰지 않음. 고양시라 앱 지역 목록 밖 |

---

## 7. 설정 값과 비밀 값

| 위치 | 항목 | 내용 |
|---|---|---|
| Secret Manager | 외부 API 키 5개 | `firebase functions:secrets:set 이름`으로 등록. 코드·Git에 넣지 않음 |
| (없음) | 서비스 계정 키 | **필요 없음.** Cloud Functions가 프로젝트 권한으로 동작 |
| Flutter | `firebase_options_dev.dart`, `firebase_options_prod.dart` | `flutterfire configure`로 생성. 공개돼도 되는 값 (보안은 보안 규칙 담당) |
| Flutter | AdMob 앱 ID·광고 단위 ID | 빌드 종류별 설정 파일. dev는 Google 테스트 ID |
| 관리자 웹 | `.env.development`, `.env.production` | `NEXT_PUBLIC_FIREBASE_*` (dev/prod 프로젝트 웹 앱 설정). 공개돼도 되는 값 |
| Google Cloud | Firebase API 키 3개 제한 | 앱 설정 파일의 API 키는 **비밀이 아니지만**(앱 안에 그대로 들어감) 공개 저장소에 올라가므로 아래처럼 묶어 둠. 키를 훔쳐도 다른 앱·사이트·다른 API에는 못 씀 (2026-12-13 적용) |
| Firebase | App Check | 앱: App Attest(iOS)·Play Integrity(Android), 웹: reCAPTCHA Enterprise. Firestore·Functions에 적용해 위조 요청 차단 (출시 직전 강제 적용) |

**API 키 제한 (Google Cloud 콘솔 > API 및 서비스 > 사용자 인증 정보)**

| 키 | 앱·사이트 제한 | 허용 API (3개 키 공통) |
|---|---|---|
| iOS key | 번들 ID `app.offhour` | Firestore(`firestore`·`datastore`), Auth(`identitytoolkit`·`securetoken`), `firebaseinstallations`, `fcmregistrations`, `firebaseremoteconfig`·`firebaseremoteconfigrealtime`, `firebase`, `firebaseappcheck`, `firebasestorage`, `firebaserules`, `cloudconfig` |
| Android key | 패키지 `app.offhour` + 디버그 키 SHA-1 | (위와 같음) |
| Browser key | `localhost:3000`, `127.0.0.1:3000`, `offhour-2026.firebaseapp.com`, `offhour-2026.web.app`, `offhour-admin.web.app`, `offhour-admin.firebaseapp.com`, `admin.offhour.app` | (위와 같음) |

- 뺀 API: Vertex AI(`firebasevertexai`)·ML·Cloud SQL 등 과금되거나 쓰지 않는 것. **앱에 새 Firebase 기능을 붙여 요청이 `API_KEY_SERVICE_BLOCKED`로 실패하면 그 API를 허용 목록에 추가**합니다.
- **출시 전 할 일**: Android 출시(업로드) 키와 Play 앱 서명 키의 SHA-1을 Android key에 추가. 관리자 웹 주소가 바뀌면 Browser key에 추가.
- GitHub 비밀 값 검사 경고(Google API Key 2건)는 위 제한을 근거로 "고치지 않음"으로 닫음. 서비스 계정 키·Secret Manager 값은 절대 저장소에 넣지 않음 (`.env*`는 `.gitignore`).

---

## 8. 비용 추정 (Firebase Blaze, 출시 6개월 목표 MAU 1만)

| 항목 | 무료 한도 (Blaze에도 동일 적용) | 오프아워 예상 | 판단 |
|---|---|---|---|
| Firestore 읽기 | 하루 5만 건 | 1회 사용 약 30건 × 하루 사용 횟수 | 하루 약 1,600회 사용까지 무료, 넘으면 소액 과금 |
| Firestore 쓰기 | 하루 2만 건 | 하루 수백~수천 | 무료 |
| Hosting 전송량 | 월 약 10GB | 공유 페이지 1회 약 30KB (이미지는 원본 주소 사용) → 월 30만 회 이상 가능 | 무료 |
| Cloud Functions | 월 200만 회 호출 | 예약 실행 월 약 70회 + 공유 페이지(CDN 캐시로 대부분 함수 미호출) + 관리자 호출 | 무료 |
| Cloud Scheduler | 계정당 작업 3개 무료, 넘으면 작업당 월 $0.10 | **5개** (FN-01~05. FN-04 인기 순위·FN-05 박람회 후보 추가, 2026-12-16) | 월 $0.20 |
| Secret Manager | 활성 비밀 값 6개 무료 | 5개 | 무료 |
| 빌드·저장 (Cloud Build·Artifact Registry) | 무료 구간 있음 | 함수 배포 시 소량 | 월 수십~수백 원 |
| Auth(익명)·FCM·Analytics·Crashlytics·Remote Config | 무료 | | 무료 |
| **합계** | | | **월 0원~수천 원** (Vercel Pro 안 대비 월 약 2.8만 원 절약) |

- 위 무료 한도는 공식 요금 페이지 기준이며, 결정 전에 최신 값을 다시 확인합니다 `[확인 필요]`.
- **예산 알림**: Google Cloud 결제 > 예산에서 월 1만 원 예산 + 50%·90%·100% 알림 설정. 함수마다 `maxInstances` 지정, 함수가 자기 자신을 다시 실행시키는 구조(무한 반복) 금지.
- **AdMob 수익은 비용과 별개로** AdMob에서 지급됩니다 (blueprint 5-3).

---

## 9. 화면 ↔ API 매핑

| 화면 | 쓰는 API |
|---|---|
| SCR-001 스플래시 | AUTH-01, API-009, API-011(알림 재예약용), RC-01, 광고 준비(3-2), ATT(3-3, 2번째 실행부터) |
| SCR-002 온보딩 지역 선택 | 없음 (LS-01, LS-02) |
| SCR-003 홈 | API-001, API-004, API-005(리스트 보기), RC-01 `home_default_view`, **ADS-04**(리스트 보기만, Should) |
| SCR-004 날짜별 행사 목록 | API-001(홈 데이터 재사용), API-011, **ADS-01** |
| SCR-005 검색 | API-003, API-011, **ADS-03** `[Should]` |
| SCR-006 내 캘린더 | API-011, API-010 (광고 없음) |
| SCR-007 설정 | 없음 |
| SCR-008 알림 설정 | 없음 (LS-05, 로컬 알림) |
| SCR-009 프리미엄 소개 | API-008 |
| SCR-010~013 앱 정보·문서 | 없음 |
| SCR-014 행사 상세 | API-002, API-011, WEB-01(공유 링크), **ADS-02** |
| SCR-015 정보 오류 신고 | API-006 |
| SCR-016 행사 제보 | API-007, PUSH-01 |
| SCR-017 지역 선택 | 없음 (LS-02) |
| SCR-018 알림 허용 안내 | PUSH-01 `[Should]` |
