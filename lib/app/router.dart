import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/categories/categories_screen.dart';
import '../features/categories/genre_events_screen.dart';
import '../features/notifications/notification_settings_screen.dart';
import '../features/push/push_inbox_screen.dart';
import '../features/onboarding/region_onboarding_screen.dart';
import '../features/onboarding/notification_onboarding_screen.dart';
import '../features/regions/region_select_sheet.dart';
import '../features/settings/settings_screen.dart';
import '../features/splash/splash_screen.dart';
import '../core/local_keys.dart';
import '../core/seoul_time.dart';
import '../features/home/home_screen.dart';
import '../features/home/widgets/day_sheet.dart';
import '../data/event_summary.dart';
import '../features/event_detail/event_detail_screen.dart';
import '../features/saves/my_calendar_screen.dart';
import '../features/report/report_sheet.dart';
import '../features/settings/about_screen.dart';
import '../features/search/search_screen.dart';
import '../features/submit/submit_screen.dart';
import 'main_shell.dart';
import 'sheet_page.dart';

/// 라우트 표는 ia.md 2절 "Flutter 라우트 매핑"과 같습니다.
/// 바텀시트 화면(SCR-015·017)은 SheetPage로 엽니다.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// 스플래시 다음 화면: 첫 실행이면 지역 선택(SCR-002), 아니면 홈.
String firstScreenAfterSplash(SharedPreferences prefs) =>
    (prefs.getBool(LocalKeys.onboardingDone) ?? false)
    ? '/home'
    : '/onboarding/region';

final routerProvider = Provider<GoRouter>((ref) {
  // SCR-001 스플래시에서 시작합니다. 홈 첫 화면 데이터가 준비되면 OffhourApp이
  // firstScreenAfterSplash로 보냅니다 (docs/architecture.md 4-3).
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: '/onboarding/region',
        builder: (_, _) => const RegionOnboardingScreen(),
      ),
      // SCR-019 첫 실행 알림 허용 (알림 권한을 물을 수 있을 때만 SCR-002 다음에)
      GoRoute(
        path: '/onboarding/notifications',
        builder: (_, _) => const NotificationOnboardingScreen(),
      ),

      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const HomeScreen(),
                routes: [
                  // SCR-004: 탭 바 위로 덮는 바텀시트
                  GoRoute(
                    path: 'day/:date',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (_, state) => SheetPage(
                      key: state.pageKey,
                      child: DaySheet(
                        day: SeoulTime.parseYmd(state.pathParameters['date']!),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'search',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, _) => const SearchScreen(),
                  ),
                ],
              ),
            ],
          ),
          // 카테고리 탭 (2026-12-26): 분류 칸 → 분류 목록
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/categories',
                builder: (_, _) => const CategoriesScreen(),
                routes: [
                  GoRoute(
                    path: ':category/:genre',
                    builder: (_, state) => GenreEventsScreen(
                      category: EventCategory.parse(
                        state.pathParameters['category'],
                      ),
                      genre: state.pathParameters['genre']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/my', builder: (_, _) => const MyCalendarScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'notifications',
                    builder: (_, _) => const NotificationSettingsScreen(),
                  ),
                  // 받은 푸시 (PUSH-02). 푸시의 link로도 열 수 있음
                  GoRoute(
                    path: 'inbox',
                    builder: (_, _) => const PushInboxScreen(),
                  ),
                  // SCR-010. 문서(SCR-011~013)는 웹 주소를 앱 안 브라우저로 엶
                  GoRoute(
                    path: 'about',
                    builder: (_, _) => const AboutScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // 공통 화면: 탭 바 위 전체 화면
      // SCR-014: 목록에서 오면 extra로 받은 요약으로 바로 그림 (알림 진입은 extra 없음)
      GoRoute(
        path: '/event/:eventId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) => EventDetailScreen(
          eventId: state.pathParameters['eventId']!,
          initial: switch (state.extra) {
            final EventSummary e => e,
            _ => null,
          },
        ),
        routes: [
          // SCR-015 정보 오류 신고: 상세 위 바텀시트
          GoRoute(
            path: 'report',
            parentNavigatorKey: rootNavigatorKey,
            pageBuilder: (_, state) => SheetPage(
              key: state.pageKey,
              child: ReportSheet(eventId: state.pathParameters['eventId']!),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/submit',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) =>
            SubmitScreen(initialTitle: state.uri.queryParameters['title']),
      ),
      // SCR-017: 홈 지역 칩·설정 "관심 지역"에서 여는 바텀시트
      GoRoute(
        path: '/region-select',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) =>
            SheetPage(key: state.pageKey, child: const RegionSelectSheet()),
      ),
    ],
  );
});
