# 오프아워(Offhour) Flutter 앱 구조 · 성능 규칙

| 항목 | 내용 |
|---|---|
| 문서 버전 | v0.2 |
| 작성일 | 2026-12-13 |
| 목표 | 빠른 시작, 바뀐 값만 다시 그리기, 가벼운 스크롤 |
| 기준 코드 | 홈 리스트 보기(`lib/features/home/`), 찜 하트(`lib/shared/widgets/save_button.dart`) |

---

## 1. 폴더 구조

```
lib/
  main.dart            시작 (4절)
  app/                 앱 루트, 라우터, 하단 탭 셸
  core/                서울 날짜, 기기 저장소 키, 공용 provider(Firebase·uid·오늘)
  data/                데이터 모델(불변·값 비교), Firestore 읽기 provider
  features/<기능>/
    <기능>_providers.dart   그 기능의 상태·파생 값
    <기능>_screen.dart      조각 배치만 (상태 구독 없음)
    widgets/                변경 단위별로 나눈 위젯
  shared/widgets/      여러 화면이 쓰는 공통 컴포넌트 (CMP-xx)
  theme/               DESIGN.md 13절 테마
```

---

## 2. 상태 관리 (Riverpod 3)

Riverpod 3은 **새 값이 이전 값과 `==`로 같으면 알림을 보내지 않습니다.** 이 성질을 이용해 "바뀐 값만 다시 그리기"를 만듭니다.

| 규칙 | 이렇게 | 이유 |
|---|---|---|
| 2-1. 값마다 provider를 나눈다 | 홈 설정은 `homeViewProvider`, `categoryFilterProvider`, `listDayProvider`, `listSortProvider`, `selectedRegionsProvider`로 따로 | 날짜를 바꿔도 정렬 버튼·종류 탭은 다시 그려지지 않음 |
| 2-2. 모델은 불변 + 값 비교 | `EventSummary`는 `@immutable` + `==`/`hashCode` | 서버 문서가 다시 와도 내용이 같으면 알림 없음 |
| 2-3. 목록·집합은 `IList`/`ISet` | `fast_immutable_collections`. 일반 `List`는 내용이 같아도 `==`가 다름 | 파생 목록을 다시 계산해도 결과가 같으면 알림 없음 |
| 2-4. 필요한 부분만 `select` | `ref.watch(listViewEventsProvider.select((a) => a.value?.length))` | 개수 글자는 순서가 바뀌어도 다시 그려지지 않음 |
| 2-5. 항목 단위 상태는 `family` | `isSavedProvider(eventId)` → `bool` | 찜을 누르면 **그 행사의 하트 하나만** 다시 그려짐 |
| 2-6. 파생 값은 provider로 | 필터·기간·정렬 적용 결과는 `listViewEventsProvider`가 계산 | 위젯 `build`에서 계산하지 않음 (다시 그릴 때마다 계산하는 낭비 방지) |
| 2-7. 날짜에 기대는 값은 `todayProvider` | 자정에 한 번만 바뀜 | D-n 배지가 하루 한 번만 다시 그려짐 |
| 2-8. 쓰기는 기다리지 않는다 | Firestore 쓰기는 휴대폰 캐시에 즉시 반영 → 구독 중인 provider가 바로 바뀜 | 오프라인에서도 즉시 반응 (`SavesController.toggle`) |
| 2-9. 이벤트 처리에서는 `ref.read` | `onPressed: () => ref.read(x.notifier).set(..)` | `build` 밖에서 `watch`하지 않음 |
| 2-10. 외부 의존은 provider로 감싼다 | `firestoreProvider`, `uidProvider`, `sharedPreferencesProvider` | 테스트에서 override (`test/helpers.dart`) |

> 확인 테스트: `test/rebuild_scope_test.dart` — 찜 하나를 바꾸면 다른 하트 provider는 알림을 받지 않음, 결과가 같으면 리스트·개수 알림 없음. `test/calendar_test.dart` — 필터를 바꾸면 숫자가 바뀐 날짜 칸만 알림.
>
> 테스트 주의: Riverpod 3는 **구독자가 없는 provider를 일시정지**합니다. `ProviderContainer`로 스트림 provider를 기다릴 때는 먼저 `c.listen(...)`을 겁니다.

---

## 3. 위젯

| 규칙 | 이렇게 |
|---|---|
| 3-1. 정적 위젯은 모두 `const` | `prefer_const_*` 린트를 **경고**로 올려 둠 (`analysis_options.yaml`). `flutter analyze` 경고 0이 기준 |
| 3-2. 화면은 배치만 | `HomeScreen`은 `StatelessWidget` + `const` 조각 목록. 상태를 구독하지 않음 |
| 3-3. 구독은 가장 작은 위젯에서 | 바뀌는 부분만 `ConsumerWidget`으로 떼어 냄: `ViewModeToggle`, `RegionSelector`, `CategoryTabs`, `WeekendCell`, `DayStripCell`, `ListHeading`, `ListSortButton`, `EventListSliver`, `SaveButton`, `DnBadge` |
| 3-4. 공통 아이템은 상태 없이 | `EventListTile`은 `StatelessWidget`. 안의 `SaveButton`·`DnBadge`만 각자 구독 |
| 3-5. 긴 목록은 builder + 높이 고정 | `SliverFixedExtentList` + `SliverChildBuilderDelegate`, `itemExtent = EventListTile.extent(114)` → 보이는 것만 만들고, 크기를 재지 않음 |
| 3-6. 목록 아이템에 `ValueKey(id)` | + `findChildIndexCallback`: 순서가 바뀌어도 아이템을 새로 만들지 않고 옮김 |
| 3-7. 이미지는 보이는 크기로 디코딩 | `CachedNetworkImage(memCacheWidth: 너비 × 화면 배율)` |
| 3-8. 가벼운 위젯 사용 | 색만 칠하면 `ColoredBox`, 여백만 있으면 `SizedBox`/`Padding` (린트 `use_colored_box`, `sized_box_for_whitespace`) |
| 3-9. `build`에서 무거운 일 금지 | 정렬·필터·날짜 계산은 provider에서. `build`는 값을 그리기만 |
| 3-10. 입력 폼은 글자마다 폼 전체를 다시 그리지 않음 | 입력칸 값에 기대는 부분(보내기 버튼, X 버튼, 나가기 확인)만 `ListenableBuilder`/`ValueListenableBuilder`로 감쌈. `setState`는 보내는 중·오류처럼 드문 변화에만, 그것도 값이 실제로 바뀔 때만 (제보·신고·피드백·검색) |

**홈 화면 구독 지도**

```
HomeScreen (구독 없음)
CategorySwipeArea (구독 없음, 좌우로 밀 때만 읽음)
├ HomeTopBar (구독 없음, 스크롤하면 올라감)
│  ├ RegionSelector ............ selectedRegionsProvider
│  └ ViewModeToggle ............ homeViewProvider
├ HomeStickyHeader (위에 고정) .. homeViewProvider.select(리스트인지)
│  ├ CategoryTabs .............. categoryFilterProvider (팝업 | 전시, 저장 안 함)
│  └ (리스트) DateStrip ........ listStripDaysProvider (자정에만 바뀜)
│     ├ WeekendCell ............ weekendCountProvider · listDayProvider.select(주말인지)
│     └ DayStripCell(날짜) ..... dayCountProvider(날짜) · listDayProvider.select(이 날짜인지)
└ HomeViewBody ................. homeViewProvider
   ├ (캘린더) MonthHeader ....... focusedMonthProvider · todayProvider.select(이번 달인지)
   │  CalendarPager ............ (구독 없음, 달이 바뀌면 ref.listen으로 페이지만 이동)
   │  └ MonthGrid(달) (구독 없음)
   │     └ DayCell(날짜) ...... dayCountProvider(날짜) · todayProvider.select(오늘/지난 날)
   │                            · openedDayProvider.select(이 날짜인지)
   │  CalendarStatus ........... monthIsEmptyProvider(달) · 에러 여부만 select
   │  DaySheet(시트, 자체 ScaffoldMessenger → 찜 토스트가 시트 위에 뜸)
   │  ├ DaySheetHeader ......... dayEventsProvider(날짜).select(개수) · 종류·지역 필터 · todayProvider.select(지난 날)
   │  └ DaySheetList ........... dayEventsProvider(날짜) → EventListTile / 로딩은 스켈레톤(CMP-08)
   └ (리스트) ListControls (구독 없음)
      ├ ListHeading ............ listDayProvider · categoryFilterProvider · listViewEventsProvider.select(개수)
      ├ ListSortButton ......... listSortProvider
      └ EventListSliver ........ listViewEventsProvider
         └ EventListTile (구독 없음)
            ├ DnBadge .......... todayProvider
            └ SaveButton ....... isSavedProvider(id)
```

**내 캘린더 구독 지도** (`lib/features/saves/`)

```
MyCalendarScreen (구독 없음, 기본 AppBar "내 캘린더", 첫 표시 때 listenManual로 비교만 시작)
  _SavedSections ................ mySectionsProvider (savedEventsProvider + todayProvider → 가볼 곳·끝난 행사)
  각 항목 하트 .................. isSavedProvider(id)
  API-010 비교 .................. SavesSync.run() — 탭 열 때·첫 표시(1시간 규칙), 당겨서 새로고침(force)
                                  비교 결과는 찜 문서에 써서 savedEventsProvider·알림 계획이 저절로 따라옴
```

**검색 구독 지도** (`lib/features/search/`)

```
SearchScreen (구독 없음, 글자를 쳐도 다시 그려지지 않음)
  _ClearButton (X) .............. 입력칸 controller만 (ValueListenableBuilder)
  _SearchProgress (진행 막대) ... searchProvider.select(새 검색 중인지)
  _SearchBody ................... searchProvider.select(어떤 화면인지: 안내·오류·결과 없음·결과)
  └ _ResultList ................. searchSectionsProvider (결과 목록 + todayProvider → 세 구역, IList)
     ├ EventListTile (구독 없음)
     └ _LoadingMore ............. searchProvider.select(다음 쪽 불러오는 중인지)
```

**행사 상세 구독 지도** (`lib/features/event_detail/`)

```
EventDetailScreen .............. eventDetailProvider(id) (문서 1개 구독, null = 찾을 수 없음) · todayProvider
  첫 화면 ...................... 목록에서 받은 요약(go_router extra)으로 바로 그림, 본문만 스켈레톤
  _SaveBar ..................... isSavedProvider(id) (찜해도 화면 전체는 다시 그려지지 않음)
  지도·공식 페이지·공유 ......... ExternalActions (테스트는 FakeExternalActions)
```

**알림 구독 지도** (`lib/features/notifications/`)

```
OffhourApp ..................... reminderPlanProvider (첫 화면 뒤 listenManual) → 바뀔 때만 예약 통째로 교체
  reminderPlanProvider ......... notificationsActiveProvider · savedEndingsProvider · todayProvider
  notificationsActiveProvider .. notifyEnabledProvider(LS-05) · notificationPermissionProvider(앱 복귀 때 재확인)
설정 "알림" 줄 ................. notificationsActiveProvider (켜짐/꺼짐)
알림 설정 화면
  PermissionBanner ............. notificationPermissionProvider.select(거부인지)
  EndingReminderSwitch ......... notifyEnabledProvider · notificationPermissionProvider
```

**푸시 구독 지도** (`lib/features/push/`)

```
OffhourApp (첫 화면 뒤 PushCenter.start)
  onMessage ..................... pushInboxProvider에 넣고 앱 안 배너 (rootMessengerKey)
  onMessageOpenedApp·initial .... 읽음으로 넣고 openPushLink (행사 push, 탭 go)
  pushTopicsProvider ............ listenManual → PushTopicSync (LS-17과 다른 토픽만 구독·해지)
     ← notificationPermissionProvider · regionNewsEnabledProvider · selectedRegionsProvider
  pushDeviceReadyProvider ....... uid·권한 준비 → registerDevice (하루 1번 fcmFid)
  onBackgroundMessage ........... (별도 isolate) LS-15에 기록 → 앱 복귀 때 PushInboxNotifier가 다시 읽음
설정 "받은 알림" 줄 ............. pushUnreadCountProvider (개수만)
받은 알림 화면
  _ReadAllButton ................ pushUnreadCountProvider
  _InboxList .................... pushInboxProvider → PushInboxTile
알림 설정 RegionNewsSwitch ....... regionNewsEnabledProvider · 권한 · 관심 지역 요약
```

FCM은 `PushGateway`로 감싸 provider로 주입합니다. 테스트는 `FakePush`(`test/helpers.dart`).

분석 이벤트(`app_open`·`screen_view`·`event_view`·`event_save`·`share_click`·`noti_open`)는 `Analytics`(`lib/core/analytics.dart`)로 감싸 `analyticsProvider`로 주입합니다. `screen_view`는 `OffhourApp`이 라우터 주소 틀(`/event/:eventId`)로 기록합니다. 테스트는 `FakeAnalytics`.

기기 기능(권한 확인, 알림 예약)은 `PermissionGateway`·`ReminderScheduler`로 감싸 provider로 주입합니다 (2-10). 테스트는 `FakePermission`·`FakeScheduler`(`test/helpers.dart`).

---

## 4. 시작 속도

| 규칙 | 이렇게 |
|---|---|
| 4-1. 첫 화면에 꼭 필요한 것만, 동시에 기다림 | `Firebase.initializeApp`, `SharedPreferences`, 날짜 형식을 `(a, b, c).wait`로 병렬 |
| 4-2. 첫 화면과 상관없는 일은 기다리지 않음 | 익명 로그인(AUTH-01), Crashlytics 설정은 `unawaited`. 알림 플러그인 준비·권한 확인·예약, 푸시 받기·토픽 구독·주소 저장은 스플래시 다음 화면을 그린 뒤(`addPostFrameCallback`). `main`에서는 백그라운드 푸시 처리 함수 등록만 (기다리지 않음). 홈 데이터는 로그인 없이 읽고, 찜은 `uidProvider`가 준비되면 이어짐 |
| 4-3. 홈 데이터가 준비될 때까지 스플래시 | 네이티브 스플래시 → 같은 `bg`의 Flutter 스플래시(`/splash`, 스트리트 그래픽 배경 `assets/brand/splash-bg.jpg` + 가운데 앱 아이콘 로고 + 작은 로딩 표시). 최소 `startupMinDuration`(2.5초)은 보여 주고, `startupProvider`가 이번 달·이번 주말 달 묶음을 서버에서 새로 받아(`calendarServerRefreshProvider`) 구독 첫 값까지, 찜 목록 첫 값까지 기다림. 최대 `startupTimeout`(8초)이 지나면 오프라인이어도 넘어감. 끝나면 `OffhourApp`이 `go`로 `/home` 또는 `/onboarding/region`으로 보내고, 그다음에 알림·푸시를 시작(알림으로 켜져도 상세가 홈 위에 열림) |
| 4-4. 무거운 초기화는 쓸 때 | 서울 시간은 UTC+9 고정 계산(시간대 DB 안 읽음). `timezone` DB는 로컬 알림 예약 때 초기화. 지역 코드는 상수(`data/regions.dart`) |
| 4-5. Firestore 캐시 활용 | 휴대폰 캐시가 기본으로 켜져 있어, 두 번째 실행부터 홈이 캐시로 바로 그려짐 |
| 4-6. 성능 확인은 프로필 빌드로 | `flutter run --profile` + DevTools의 "Track widget rebuilds". 디버그 빌드는 느린 게 정상 |

---

## 5. 새 화면을 만들 때 점검표

- [ ] 화면 위젯은 배치만 하고 `const` 조각으로 이뤄져 있는가
- [ ] 바뀌는 값마다 가장 작은 `ConsumerWidget`이 그 값만 구독하는가 (필요하면 `select`)
- [ ] 목록·모델이 값 비교(`IList`, `==`)인가
- [ ] 계산은 provider에 있고 `build`에는 없는가
- [ ] 긴 목록은 builder + 고정 높이(가능하면) + `ValueKey`인가
- [ ] `flutter analyze` 경고 0, 바뀐 값만 알리는지 provider 테스트가 있는가
