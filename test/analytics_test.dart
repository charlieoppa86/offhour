import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/app/router.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/event_detail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 분석 이벤트 (prd 0-2): app_open · screen_view · event_view · event_save · share_click · noti_open
void main() {
  late FakeAnalytics analytics;
  late FakeScheduler scheduler;
  late ProviderContainer container;
  final run = ev('run', '2026-12-01', '2026-12-31');

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'notify_prompt_shown': true,
    });
    final prefs = await SharedPreferences.getInstance();
    analytics = FakeAnalytics();
    scheduler = FakeScheduler();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(
            analytics: analytics,
            scheduler: scheduler,
            saves: FakeSaves(),
            details: {
              'run': EventDetail(
                summary: run,
                address: '서울 성동구 연무장길 1',
                sourceName: '브랜드 공식 인스타그램',
              ),
            },
          ),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(
      tester.element(find.byType(OffhourApp)),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('시작: app_open 한 번 + 홈 screen_view (스플래시는 기록 안 함)', (
    tester,
  ) async {
    await start(tester);
    expect(analytics.logged, ['app_open', 'screen_view /home']);
  });

  testWidgets('상세: 라우트 틀로 screen_view + event_view, 찜·공유 기록', (tester) async {
    await start(tester);
    analytics.logged.clear();

    container.read(routerProvider).push('/event/run', extra: run);
    await settle(tester);
    expect(analytics.logged, [
      'screen_view /event/:eventId', // 행사 ID는 화면 이름에 넣지 않음
      'event_view run',
    ]);

    await tester.tap(find.widgetWithText(FilledButton, '찜하기'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '찜 취소'));
    await settle(tester);
    await tester.tap(find.byTooltip('공유하기'));
    await settle(tester);
    expect(analytics.logged.skip(2), [
      'event_save run popup', // 찜 취소는 기록하지 않음
      'share_click run',
    ]);

    // 뒤로 → 홈을 다시 기록
    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(analytics.logged.last, 'screen_view /home');
  });

  testWidgets('종료 알림을 눌러 들어오면 noti_open reminder', (tester) async {
    await start(tester);
    analytics.logged.clear();
    scheduler.onOpen!('run');
    await settle(tester);
    expect(analytics.logged, [
      'noti_open reminder',
      'screen_view /event/:eventId',
      'event_view run',
    ]);
  });
}
