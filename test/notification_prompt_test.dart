import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoAlertDialog;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/features/home/widgets/calendar_view.dart';
import 'package:offhour/features/home/widgets/day_sheet.dart';
import 'package:offhour/features/notifications/notification_gateways.dart';
import 'package:offhour/features/notifications/notification_prompt.dart';
import 'package:offhour/shared/widgets/save_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 16일(오늘)에 열린 행사: a는 18일 종료(3일 안), b는 다음 달까지
final _dec = {
  '2026-12': [
    ev('a', '2026-12-10', '2026-12-18'),
    ev('b', '2026-12-15', '2027-01-05'),
  ],
};

void main() {
  late SharedPreferences prefs;
  late FakePermission permission;
  late FakeSaves saves;

  Future<void> openDay16(
    WidgetTester tester,
    NotiPermission initial, {
    NotiPermission afterRequest = NotiPermission.granted,
  }) async {
    // 캘린더 날짜 칸(16일)에서 시작하는 흐름이라 캘린더 보기로 고정
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'home_view_mode': 'calendar',
    });
    prefs = await SharedPreferences.getInstance();
    permission = FakePermission(initial, afterRequest: afterRequest);
    saves = FakeSaves();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(months: _dec, saves: saves, permission: permission),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is DayCell && w.day == DateTime.utc(2026, 12, 16),
        ),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 시트 안 하트: 0 = a(곧 종료), 1 = b
  Future<void> tapHeart(WidgetTester tester, int index) async {
    await tester.tap(
      find
          .descendant(
            of: find.byType(DaySheet),
            matching: find.byType(SaveButton),
          )
          .at(index),
    );
    await tester.pumpAndSettle();
  }

  final dialog = find.byType(NotificationPromptDialog);

  testWidgets('UC-01 첫 찜 → 안내 → 알림 받기 → 허용 → 약속 토스트, 다시 안 뜸', (tester) async {
    await openDay16(tester, NotiPermission.requestable);
    await tapHeart(tester, 1);

    expect(dialog, findsOneWidget);
    expect(find.text('끝나기 전에 알려드릴까요?'), findsOneWidget);
    expect(prefs.getBool('notify_prompt_shown'), isTrue);

    await tester.tap(find.text('알림 받기'));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(permission.requests, 1);
    expect(find.text('끝나기 3일 전에 알려드릴게요'), findsOneWidget);
    expect(saves.ids, {'b'});

    // 두 번째 찜: 안내 없이, 알림이 켜졌으니 약속 문구
    await tapHeart(tester, 1); // 찜 취소
    await tapHeart(tester, 1); // 다시 찜
    expect(dialog, findsNothing);
    expect(find.text('찜했어요. 끝나기 3일 전에 알려드릴게요'), findsOneWidget);
  });

  testWidgets('UC-02 시스템 창에서 거부 → 찜은 유지 + 설정 안내 토스트', (tester) async {
    await openDay16(
      tester,
      NotiPermission.requestable,
      afterRequest: NotiPermission.blocked,
    );
    await tapHeart(tester, 1);
    await tester.tap(find.text('알림 받기'));
    await tester.pumpAndSettle();
    expect(find.text('설정에서 언제든 켤 수 있어요'), findsOneWidget);
    expect(saves.ids, {'b'});
  });

  testWidgets('UC-03 "나중에" → 토스트, 두 번째 찜엔 안 뜨고 "찜했어요"만', (tester) async {
    await openDay16(tester, NotiPermission.requestable);
    await tapHeart(tester, 1);
    await tester.tap(find.text('나중에'));
    await tester.pumpAndSettle();
    expect(permission.requests, 0);
    expect(find.text('설정에서 언제든 켤 수 있어요'), findsOneWidget);

    await tapHeart(tester, 1);
    await tapHeart(tester, 1);
    expect(dialog, findsNothing);
    expect(find.text('찜했어요'), findsOneWidget);
  });

  testWidgets('UC-04 이미 거부된 상태 → 시스템 창 없이 "설정 열기" 안내', (tester) async {
    await openDay16(tester, NotiPermission.blocked);
    await tapHeart(tester, 1);
    await tester.tap(find.text('알림 받기'));
    await tester.pumpAndSettle();
    expect(permission.requests, 0);
    expect(find.text('휴대폰 설정에서 알림을 켜 주세요'), findsOneWidget);

    await tester.tap(find.text('설정 열기'));
    await tester.pump();
    expect(permission.settingsOpened, 1);
  });

  testWidgets('UC-05 3일 안에 끝나는 행사가 첫 찜 → 안내는 뜨고, 허용 후엔 서두르라는 문구', (
    tester,
  ) async {
    await openDay16(tester, NotiPermission.requestable);
    await tapHeart(tester, 0);
    expect(dialog, findsOneWidget);
    await tester.tap(find.text('알림 받기'));
    await tester.pumpAndSettle();
    expect(find.text('찜했어요. 곧 끝나니 서둘러 주세요'), findsOneWidget);
  });

  testWidgets('이미 알림 권한이 있으면 안내하지 않음', (tester) async {
    await openDay16(tester, NotiPermission.granted);
    await tapHeart(tester, 1);
    expect(dialog, findsNothing);
    expect(find.text('찜했어요. 끝나기 3일 전에 알려드릴게요'), findsOneWidget);
  });

  testWidgets('iOS에서는 Cupertino 다이얼로그로, 버튼도 동작', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await openDay16(tester, NotiPermission.requestable);
    await tapHeart(tester, 1);
    expect(find.byType(CupertinoAlertDialog), findsOneWidget);
    await tester.tap(find.text('알림 받기'));
    await tester.pumpAndSettle();
    expect(permission.requests, 1);
    debugDefaultTargetPlatformOverride = null;
  });
}
