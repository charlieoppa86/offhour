import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/onboarding/region_onboarding_screen.dart';
import '../features/regions/region_select_sheet.dart';
import '../core/local_keys.dart';
import '../core/providers.dart';
import '../core/seoul_time.dart';
import '../features/home/home_screen.dart';
import '../features/home/widgets/day_sheet.dart';
import '../shared/widgets/placeholder_screen.dart';
import 'main_shell.dart';
import 'sheet_page.dart';

/// 라우트 표는 ia.md 2절 "Flutter 라우트 매핑"과 같습니다.
/// 바텀시트·다이얼로그 화면(SCR-015·018)은 지금은 페이지로 두고,
/// 화면을 만들 때 시트/다이얼로그 Page로 바꿉니다.
final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  GoRoute page(
    String path,
    String id,
    String title, {
    List<RouteBase> routes = const [],
    bool root = false,
  }) {
    return GoRoute(
      path: path,
      parentNavigatorKey: root ? rootNavigatorKey : null,
      builder: (context, state) =>
          PlaceholderScreen(screenId: id, title: title),
      routes: routes,
    );
  }

  // SCR-001 스플래시는 네이티브 스플래시만 씁니다. 첫 화면을 여기서 바로 정해
  // Flutter 스플래시 화면을 한 번 더 그리지 않습니다 (docs/architecture.md 4절).
  final onboarded =
      ref.read(sharedPreferencesProvider).getBool(LocalKeys.onboardingDone) ??
      false;

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: onboarded ? '/home' : '/onboarding/region',
    routes: [
      GoRoute(
        path: '/onboarding/region',
        builder: (_, _) => const RegionOnboardingScreen(),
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
                  page('search', 'SCR-005', '검색'),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/my',
                builder: (_, _) => const PlaceholderScreen(
                  screenId: 'SCR-006',
                  title: '내 캘린더',
                  showAppBar: false,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, _) => PlaceholderScreen(
                  screenId: 'SCR-007',
                  title: '설정',
                  showAppBar: false,
                  links: [
                    ('알림 설정', () => context.go('/settings/notifications')),
                    ('프리미엄', () => context.go('/settings/premium')),
                    ('앱 정보', () => context.go('/settings/about')),
                  ],
                ),
                routes: [
                  page('notifications', 'SCR-008', '알림 설정'),
                  page('premium', 'SCR-009', '프리미엄 소개'),
                  page(
                    'about',
                    'SCR-010',
                    '앱 정보',
                    routes: [
                      page('terms', 'SCR-011', '이용약관'),
                      page('privacy', 'SCR-012', '개인정보 처리방침'),
                      page('sources', 'SCR-013', '데이터 출처'),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // 공통 화면: 탭 바 위 전체 화면
      page(
        '/event/:eventId',
        'SCR-014',
        '행사 상세',
        root: true,
        routes: [page('report', 'SCR-015', '정보 오류 신고', root: true)],
      ),
      page('/submit', 'SCR-016', '행사 제보', root: true),
      // SCR-017: 홈 지역 칩·설정 "관심 지역"에서 여는 바텀시트
      GoRoute(
        path: '/region-select',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) =>
            SheetPage(key: state.pageKey, child: const RegionSelectSheet()),
      ),
      page('/permission/notification', 'SCR-018', '알림 허용 안내', root: true),
    ],
  );
});
