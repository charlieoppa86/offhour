import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/auth.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
        anonymousSignInProvider.overrideWithValue(() async {}),
      ],
      child: const OffhourApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(SeoulTime.init);

  testWidgets('첫 실행이면 지역 선택으로 간다', (tester) async {
    await pumpApp(tester, {});
    expect(find.text('SCR-002'), findsOneWidget);

    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();
    expect(find.text('SCR-003'), findsOneWidget);
  });

  testWidgets('온보딩을 마쳤으면 홈과 하단 탭 3개가 보인다', (tester) async {
    await pumpApp(tester, {'onboarding_done': true});
    expect(find.text('SCR-003'), findsOneWidget);
    for (final label in ['홈', '내 캘린더', '설정']) {
      expect(find.text(label), findsWidgets);
    }

    await tester.tap(find.text('설정').last);
    await tester.pumpAndSettle();
    expect(find.text('SCR-007'), findsOneWidget);
  });

  test('D-n은 서울 날짜 기준', () {
    expect(SeoulTime.daysUntil(SeoulTime.today()), 0);
    expect(
      SeoulTime.daysUntil(SeoulTime.today().add(const Duration(days: 3))),
      3,
    );
  });
}
