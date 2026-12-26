import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/data/regions.dart';
import 'package:offhour/features/home/home_screen.dart';
import 'package:offhour/features/home/widgets/calendar_view.dart';
import 'package:offhour/features/home/widgets/category_tabs.dart';
import 'package:offhour/features/home/widgets/home_top_bar.dart';
import 'package:offhour/features/home/widgets/list_controls.dart';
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

/// 전체 지역(칩이 모두 칠해짐)에서 [keep]만 남기고 나머지 칩을 눌러 뺌
Future<void> keepOnly(
  WidgetTester tester,
  Finder Function(String name) chip,
  List<String> keep,
) async {
  for (final name in Regions.names.values.where((n) => !keep.contains(n))) {
    await tester.ensureVisible(chip(name));
    await tester.tap(chip(name));
  }
  await tester.pump();
}

void main() {
  testWidgets('첫 실행: 처음엔 모든 지역이 칠해져 있고, 2곳만 남기고 시작하면 홈 칩이 "성수, 용산"', (
    tester,
  ) async {
    await pumpApp(tester, {});
    expect(find.text('주로 어디에서 놀아요?'), findsOneWidget);
    expect(find.text('전체 지역으로 시작하기'), findsOneWidget);
    final chips = tester.widgetList<FilterChip>(find.byType(FilterChip));
    expect(chips, hasLength(Regions.names.length));
    expect(chips.every((c) => c.selected), isTrue);

    await keepOnly(tester, find.text, ['성수', '용산']);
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
      await tester.tap(find.byType(RegionSelector));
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
      // 전체 지역이면 칩이 모두 칠해진 상태로 열림
      expect(
        tester
            .widgetList<FilterChip>(find.byType(FilterChip))
            .every((c) => c.selected),
        isTrue,
      );
      await keepOnly(tester, inSheet, ['을지로', '성수']);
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
          of: find.byType(RegionSelector),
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
          of: find.byType(RegionSelector),
          matching: find.text('전체 지역'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('모두 고르면 전체 지역(빈 값)으로 저장', (tester) async {
      await openSheet(tester, ['seongsu']);
      for (final name in Regions.names.values.where((n) => n != '성수')) {
        await tester.ensureVisible(inSheet(name));
        await tester.tap(inSheet(name));
      }
      await tester.pump();
      await tester.tap(inSheet('전체 지역 보기'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('selected_regions'), isEmpty);
      expect(
        find.descendant(
          of: find.byType(RegionSelector),
          matching: find.text('전체 지역'),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('온보딩을 마쳤으면 바로 홈 + 하단 탭 4개 (홈 · 카테고리 · 찜한 곳 · 설정)', (
    tester,
  ) async {
    await pumpApp(tester, {'onboarding_done': true});
    expect(find.byType(HomeScreen), findsOneWidget);
    final labels = tester
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .map((d) => d.label);
    expect(labels, ['홈', '카테고리', '찜한 곳', '설정']);
    // 찜한 곳 탭은 하트 (선택 전 빈 하트)
    final saves = tester.widget<NavigationDestination>(
      find.widgetWithText(NavigationDestination, '찜한 곳'),
    );
    expect((saves.icon as Icon).icon, Symbols.favorite);
    expect((saves.icon as Icon).fill, isNull);
    // 처음에는 리스트 보기로 시작
    expect(find.byType(EventListTile), findsWidgets);
    expect(find.byType(DayCell), findsNothing);
  });

  testWidgets('리스트 보기: 오늘 열린 팝업을 종료 임박순으로 보여줌', (tester) async {
    await pumpApp(tester, {'onboarding_done': true, 'home_view_mode': 'list'});
    expect(find.byType(EventListTile), findsNWidgets(2));
    expect(find.text('오늘(12월 16일) 열려 있는 팝업 2곳'), findsOneWidget);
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
    await keepOnly(
      tester,
      (name) => find.descendant(
        of: find.byType(RegionSelectSheet),
        matching: find.text(name),
      ),
      ['송파'],
    );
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
        of: find.byType(RegionSelector),
        matching: find.text('송파'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('날짜 띠: 주말·날짜를 누르면 제목과 목록이 바뀜', (tester) async {
    await pumpApp(tester, {'onboarding_done': true, 'home_view_mode': 'list'});
    // a는 12.18 종료라 주말(12.19~20)에는 b만
    await tester.tap(find.byType(WeekendCell));
    await tester.pumpAndSettle();
    expect(find.text('이번 주말(12.19~20) 열려 있는 팝업 1곳'), findsOneWidget);
    expect(find.byType(EventListTile), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(RegExp('^12월 18일 금요일')));
    await tester.pumpAndSettle();
    expect(find.text('12월 18일(금) 열려 있는 팝업 2곳'), findsOneWidget);
  });

  testWidgets('팝업이 없으면 "전시 보기"로 전시 탭으로 넘어감', (tester) async {
    await pumpApp(tester, {'onboarding_done': true, 'home_view_mode': 'list'});
    await tester.tap(find.text('전시'));
    await tester.pumpAndSettle();
    expect(find.text('이 날 열린 전시가 없어요'), findsOneWidget);
    expect(find.text('전시 보기'), findsNothing); // 전시 탭에는 버튼 없음

    await tester.tap(find.text('팝업'));
    await tester.pumpAndSettle();
    expect(find.byType(EventListTile), findsNWidgets(2));
  });

  testWidgets('좌우로 밀면 팝업 ↔ 전시 ↔ 박람회', (tester) async {
    await pumpApp(tester, {'onboarding_done': true, 'home_view_mode': 'list'});
    final list = find.byType(EventListTile).first;
    await tester.fling(list, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('오늘(12월 16일) 열려 있는 전시 0곳'), findsOneWidget);

    await tester.fling(
      find.text('이 날 열린 전시가 없어요'),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('오늘(12월 16일) 열려 있는 박람회 0곳'), findsOneWidget);

    // 박람회(마지막)에서 왼쪽으로 더 밀어도 그대로
    await tester.fling(
      find.text('이 날 열린 박람회가 없어요'),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('오늘(12월 16일) 열려 있는 박람회 0곳'), findsOneWidget);

    await tester.fling(
      find.text('이 날 열린 박람회가 없어요'),
      const Offset(300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    await tester.fling(find.text('이 날 열린 전시가 없어요'), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('오늘(12월 16일) 열려 있는 팝업 2곳'), findsOneWidget);
  });

  testWidgets('박람회 탭: 박람회만 보이고, 없으면 "팝업 보기"', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'home_view_mode': 'list',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(
            months: {
              '2026-12': [
                ev('a', '2026-12-01', '2026-12-18'),
                ev(
                  'fair1',
                  '2026-12-15',
                  '2026-12-20',
                  category: EventCategory.fair,
                ),
              ],
            },
          ),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('박람회'), findsOneWidget); // 종류 탭 3개: 팝업 | 전시 | 박람회
    await tester.tap(find.text('박람회'));
    await tester.pumpAndSettle();
    expect(find.text('오늘(12월 16일) 열려 있는 박람회 1곳'), findsOneWidget);
    final ids = tester
        .widgetList<EventListTile>(find.byType(EventListTile))
        .map((t) => t.event.id);
    expect(ids, ['fair1']);
    expect(find.textContaining('박람회 · 삼성'), findsNothing); // 지역은 성수
    expect(find.textContaining('박람회 · 성수'), findsOneWidget);

    // 박람회가 없는 날(21일) → "팝업 보기"로 팝업 탭
    await tester.tap(find.bySemanticsLabel(RegExp('^12월 21일')));
    await tester.pumpAndSettle();
    expect(find.text('이 날 열린 박람회가 없어요'), findsOneWidget);
    await tester.tap(find.text('팝업 보기'));
    await tester.pumpAndSettle();
    // 팝업 탭으로 넘어감 (21일엔 팝업도 끝나 0곳)
    expect(find.text('12월 21일(월) 열려 있는 팝업 0곳'), findsOneWidget);
  });

  testWidgets('아래로 스크롤하면 지역 줄은 올라가고 종류 탭·날짜 띠는 위에 고정', (tester) async {
    tester.view.physicalSize = const Size(390, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, {'onboarding_done': true, 'home_view_mode': 'list'});

    final tabsTop = tester.getTopLeft(find.byType(CategoryTabs)).dy;
    // 목록 자리(아래쪽)를 잡고 위로 끌어올림
    await tester.dragFrom(const Offset(200, 250), const Offset(0, -200));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.byType(CategoryTabs)).dy, lessThan(tabsTop));
    // 스크롤 영역 맨 위(안전 영역 아래)에 붙음
    expect(
      tester.getTopLeft(find.byType(CategoryTabs)).dy,
      tester.getTopLeft(find.byType(CustomScrollView)).dy,
    );
    expect(find.byType(WeekendCell).hitTestable(), findsOneWidget);
    expect(find.byType(RegionSelector).hitTestable(), findsNothing);
  });
}
