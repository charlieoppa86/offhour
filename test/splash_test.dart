import 'dart:async';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/home/home_screen.dart';
import 'package:offhour/features/splash/splash_screen.dart';
import 'package:offhour/features/splash/startup_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// SCR-001: 홈 첫 화면 데이터가 준비될 때까지 스플래시에서 기다림
void main() {
  late StreamController<IList<EventSummary>> month;

  Future<void> pumpSplash(WidgetTester tester, {bool onboarded = true}) async {
    month = StreamController<IList<EventSummary>>();
    addTearDown(month.close);
    // 스플래시만 보려고 캘린더 보기로 고정 (리스트 보기는 데이터가 안 오면 로딩 표시가 계속 돎)
    SharedPreferences.setMockInitialValues({
      'onboarding_done': onboarded,
      'home_view_mode': 'calendar',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          // 테스트 기준일 2026-12-16: 이번 달·이번 주말 모두 12월
          ...fakeBackend(monthStream: (_) => month.stream),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pump();
  }

  testWidgets('로고와 로딩 표시, 데이터가 빨리 와도 최소 2.5초는 스플래시', (tester) async {
    await pumpSplash(tester);
    expect(find.bySemanticsLabel('오프아워'), findsOneWidget);
    expect(find.text('심심할 땐 여기로, 오프아워'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    month.add([ev('a', '2026-12-01', '2026-12-31')].lock); // 데이터는 바로 옴
    await tester.pump(startupMinDuration - const Duration(milliseconds: 100));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('데이터가 2.5초보다 늦으면 데이터가 올 때까지 기다림', (tester) async {
    await pumpSplash(tester);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(SplashScreen), findsOneWidget);

    month.add([ev('a', '2026-12-01', '2026-12-31')].lock);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('끝내 오지 않아도(오프라인) 제한 시간 뒤 홈으로', (tester) async {
    await pumpSplash(tester);
    await tester.pump(startupTimeout - const Duration(milliseconds: 100));
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('첫 실행이면 스플래시 다음 지역 선택', (tester) async {
    await pumpSplash(tester, onboarded: false);
    month.add(const IListConst([]));
    await tester.pumpAndSettle();
    expect(find.text('주로 어디에서 놀아요?'), findsOneWidget);
  });
}
