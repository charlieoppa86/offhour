import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/regions.dart';
import 'package:offhour/features/home/home_screen.dart';
import 'package:offhour/features/home/widgets/home_filter_bar.dart';
import 'package:offhour/features/regions/region_select_sheet.dart';
import 'package:offhour/features/settings/settings_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/shared/widgets/event_list_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<void> pumpApp(
  WidgetTester tester,
  Map<String, Object> prefsValues,
) async {
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(
          months: {
            '2026-12': [
              ev('a', '2026-12-01', '2026-12-18'),
              ev('b', '2026-12-10', '2026-12-31'),
            ],
          },
        ),
      ],
      child: const OffhourApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('첫 실행: 지역 2곳 고르고 시작하면 홈 칩이 "성수, 용산"', (tester) async {
    await pumpApp(tester, {});
    expect(find.text('주로 어디에서 놀아요?'), findsOneWidget);
    expect(find.text('전체 지역으로 시작하기'), findsOneWidget);

    await tester.tap(find.text('용산'));
    await tester.tap(find.text('성수'));
    await tester.pump();
    await tester.tap(find.text('2개 지역으로 시작하기'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('성수, 용산'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_done'), isTrue);
    expect(
      prefs.getStringList('selected_regions'),
      unorderedEquals(['seongsu', 'yongsan']),
    );
  });

  testWidgets('첫 실행: 건너뛰면 지역 저장 없이 홈', (tester) async {
    await pumpApp(tester, {});
    await tester.tap(find.text('성수'));
    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();
    expect(find.text('전체 지역'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('selected_regions'), isNull);
  });

  group('지역 선택 시트 (SCR-017)', () {
    Future<void> openSheet(WidgetTester tester, [List<String>? saved]) async {
      await pumpApp(tester, {
        'onboarding_done': true,
        'selected_regions': ?saved,
      });
      await tester.tap(find.byType(RegionFilterChip));
      await tester.pumpAndSettle();
      expect(find.byType(RegionSelectSheet), findsOneWidget);
    }

    Finder inSheet(String text) => find.descendant(
      of: find.byType(RegionSelectSheet),
      matching: find.text(text),
    );

    testWidgets('적용하면 저장하고 홈 칩·캘린더 숫자가 바뀜', (tester) async {
      await openSheet(tester);
      expect(inSheet('전체 지역 보기'), findsOneWidget);
      await tester.tap(inSheet('을지로'));
      await tester.tap(inSheet('성수'));
      await tester.pump();
      await tester.tap(inSheet('2개 지역 보기'));
      await tester.pumpAndSettle();

      expect(find.byType(RegionSelectSheet), findsNothing);
      expect(find.text('성수, 을지로'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getStringList('selected_regions'),
        unorderedEquals(['seongsu', 'euljiro']),
      );
    });

    testWidgets('적용 없이 닫으면 변경을 버림', (tester) async {
      await openSheet(tester, ['seongsu']);
      await tester.tap(inSheet('용산'));
      await tester.tap(inSheet('홍대'));
      await tester.pump();
      // 바깥(어두운 배경)을 눌러 닫기
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.byType(RegionSelectSheet), findsNothing);
      expect(
        find.descendant(
          of: find.byType(RegionFilterChip),
          matching: find.text('성수'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('"전체 지역"을 누르고 적용하면 필터 해제', (tester) async {
      await openSheet(tester, ['seongsu', 'yongsan']);
      expect(inSheet('2개 지역 보기'), findsOneWidget);
      await tester.tap(inSheet('전체 지역'));
      await tester.pump();
      await tester.tap(inSheet('전체 지역 보기'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(RegionFilterChip),
          matching: find.text('전체 지역'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('11개를 모두 고르면 전체 지역(빈 값)으로 저장', (tester) async {
      await openSheet(tester, ['seongsu']);
      for (final name in Regions.names.values.where((n) => n != '성수')) {
        await tester.tap(inSheet(name));
      }
      await tester.pump();
      await tester.tap(inSheet('11개 지역 보기'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('selected_regions'), isEmpty);
      expect(
        find.descendant(
          of: find.byType(RegionFilterChip),
          matching: find.text('전체 지역'),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('온보딩을 마쳤으면 바로 홈 + 하단 탭 3개', (tester) async {
    await pumpApp(tester, {'onboarding_done': true});
    expect(find.byType(HomeScreen), findsOneWidget);
    for (final label in ['홈', '내 캘린더', '설정']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('리스트 보기: 이번 주 행사를 종료 임박순으로 보여줌', (tester) async {
    await pumpApp(tester, {'onboarding_done': true, 'home_view_mode': 'list'});
    expect(find.byType(EventListTile), findsNWidgets(2));
    expect(find.text('2곳'), findsOneWidget);
    expect(find.text('D-2'), findsOneWidget); // a: 12.18 종료
    expect(find.text('D-15'), findsOneWidget); // b: 12.31 종료

    final ids = tester
        .widgetList<EventListTile>(find.byType(EventListTile))
        .map((t) => t.event.id);
    expect(ids, ['a', 'b']);
  });

  testWidgets('설정 관심 지역: 송파 적용 → 설정·홈 칩 모두 "송파"', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: '오프아워',
      packageName: 'app.offhour',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await pumpApp(tester, {'onboarding_done': true});
    await tester.tap(find.widgetWithText(NavigationDestination, '설정'));
    await tester.pumpAndSettle();

    final tile = find.byType(InterestRegionTile);
    expect(
      find.descendant(of: tile, matching: find.text('전체 지역')),
      findsOneWidget,
    );
    expect(find.text('v1.0.0'), findsOneWidget);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(RegionSelectSheet),
        matching: find.text('송파'),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('1개 지역 보기'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: tile, matching: find.text('송파')),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(NavigationDestination, '홈'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(RegionFilterChip),
        matching: find.text('송파'),
      ),
      findsOneWidget,
    );
  });
}
