import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/features/feedback/feedback_sheet.dart';
import 'package:offhour/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  late FakeFeedback feedback;

  Future<void> openSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'notify_prompt_shown': true,
    });
    final prefs = await SharedPreferences.getInstance();
    feedback = FakeFeedback();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appVersionProvider.overrideWith((_) async => '1.0.0'),
          ...fakeBackend(feedback: feedback),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, '설정'));
    await tester.pumpAndSettle();
  }

  testWidgets('프리미엄: 화면 이동 대신 무료 이용 기간 안내', (tester) async {
    await openSettings(tester);
    expect(find.text('출시 예정'), findsOneWidget);
    await tester.tap(find.text('프리미엄'));
    await tester.pumpAndSettle();
    expect(find.byType(PremiumNoticeDialog), findsOneWidget);
    expect(find.text('지금은 무료 이용 기간이에요'), findsOneWidget);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.byType(PremiumNoticeDialog), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('피드백 보내기: 행사 제보하기 바로 아래, 모달에서 글 쓰고 보내기', (tester) async {
    await openSettings(tester);
    final submitY = tester.getTopLeft(find.text('행사 제보하기')).dy;
    final feedbackY = tester.getTopLeft(find.text('피드백 보내기')).dy;
    expect(feedbackY, greaterThan(submitY));
    expect(feedbackY, lessThan(tester.getTopLeft(find.text('프리미엄')).dy));

    await tester.tap(find.text('피드백 보내기'));
    await tester.pumpAndSettle();
    expect(find.byType(FeedbackSheet), findsOneWidget);

    // 빈 글은 보낼 수 없음
    final send = find.widgetWithText(FilledButton, '보내기');
    expect(tester.widget<FilledButton>(send).onPressed, isNull);

    // 실패하면 안내 후 다시 시도
    feedback.result = false;
    await tester.enterText(find.byType(TextField), '  다크모드도 있으면 좋겠어요  ');
    await tester.pump();
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.textContaining('보내지 못했어요'), findsOneWidget);
    expect(find.byType(FeedbackSheet), findsOneWidget);

    feedback.result = true;
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(feedback.sent.last, '다크모드도 있으면 좋겠어요');
    expect(find.byType(FeedbackSheet), findsNothing);
    expect(find.text('피드백을 보냈어요. 고마워요'), findsOneWidget);
  });
}
