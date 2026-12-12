import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/features/home/home_screen.dart';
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
  testWidgets('첫 실행이면 지역 선택으로 가고, 시작하면 홈', (tester) async {
    await pumpApp(tester, {});
    expect(find.text('SCR-002'), findsOneWidget);

    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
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
}
