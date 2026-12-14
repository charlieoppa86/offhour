import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/features/home/home_screen.dart';
import 'package:offhour/features/notifications/notification_gateways.dart';
import 'package:offhour/features/onboarding/notification_onboarding_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// SCR-019 첫 실행 알림 허용 (지역 선택 다음 단계)
void main() {
  late FakePermission permission;
  late FakePush push;

  Future<SharedPreferences> start(
    WidgetTester tester,
    NotiPermission status, {
    NotiPermission afterRequest = NotiPermission.granted,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    permission = FakePermission(status, afterRequest: afterRequest);
    push = FakePush();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(permission: permission, push: push),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('전체 지역으로 시작하기'));
    await tester.pumpAndSettle();
    return prefs;
  }

  testWidgets('물어볼 수 있으면 지역 다음에 안내 → 알림 받기 → 시스템 권한 → 홈', (tester) async {
    final prefs = await start(tester, NotiPermission.requestable);
    expect(find.byType(NotificationOnboardingScreen), findsOneWidget);
    expect(prefs.getBool('onboarding_done'), isNull); // 아직 끝나지 않음

    await tester.tap(find.text('알림 받기'));
    await tester.pumpAndSettle();
    expect(permission.requests, 1);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(prefs.getBool('onboarding_done'), isTrue);
    expect(prefs.getBool('notify_prompt_shown'), isTrue); // 첫 찜 때 다시 묻지 않음
    expect(prefs.getBool('region_news_enabled'), isFalse); // 체크 안 하면 지역 알림은 꺼짐
    expect(push.topics, {'all'});
  });

  testWidgets('관심 지역 새 행사 알림을 체크하고 받으면 지역 토픽도 구독', (tester) async {
    final prefs = await start(tester, NotiPermission.requestable);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('알림 받기'));
    await tester.pumpAndSettle();
    expect(prefs.getBool('region_news_enabled'), isTrue);
    expect(push.topics, contains('region-seongsu'));
  });

  testWidgets('시스템 창에서 거부해도 홈으로, 안내 토스트', (tester) async {
    await start(
      tester,
      NotiPermission.requestable,
      afterRequest: NotiPermission.blocked,
    );
    await tester.tap(find.text('알림 받기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('설정에서 언제든 켤 수 있어요'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('나중에 → 아무것도 묻지 않고 홈 (첫 찜 때 한 번 더 안내)', (tester) async {
    final prefs = await start(tester, NotiPermission.requestable);
    await tester.tap(find.text('나중에'));
    await tester.pumpAndSettle();
    expect(permission.requests, 0);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(prefs.getBool('onboarding_done'), isTrue);
    expect(prefs.getBool('notify_prompt_shown'), isNull);
  });

  for (final status in [NotiPermission.granted, NotiPermission.blocked]) {
    testWidgets('이미 ${status.name}인 기기면 이 단계 없이 바로 홈', (tester) async {
      await start(tester, status);
      expect(find.byType(NotificationOnboardingScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  }
}
