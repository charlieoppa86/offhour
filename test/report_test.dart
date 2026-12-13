import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/app/router.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/event_detail.dart';
import 'package:offhour/features/report/report_gateway.dart';
import 'package:offhour/features/report/report_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

final _event = ev('run', '2026-12-01', '2026-12-20');
final _detail = EventDetail(
  summary: _event,
  address: '서울 성동구 연무장길 1',
  sourceName: '공식 인스타그램',
);

void main() {
  late FakeReports reports;
  late SharedPreferences prefs;

  /// 상세를 열고 "정보가 달라요"로 신고 시트를 엶
  Future<void> openSheet(
    WidgetTester tester, {
    Map<String, Object> prefsValues = const {},
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      ...prefsValues,
    });
    prefs = await SharedPreferences.getInstance();
    reports = FakeReports();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(details: {'run': _detail}, reports: reports),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();
    ProviderScope.containerOf(tester.element(find.byType(OffhourApp)))
        .read(routerProvider)
        .push('/event/run', extra: _event);
    await tester.pumpAndSettle();
    final entry = find.text('정보가 달라요');
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(ReportSheet), findsOneWidget);
  }

  FilledButton submitButton(WidgetTester tester) => tester.widget<FilledButton>(
    find.descendant(
      of: find.byType(ReportSheet),
      matching: find.byType(FilledButton),
    ),
  );

  testWidgets('UC-01 사유 선택 → 알려주기 → 시트 닫힘 + 감사 토스트, 오늘 기록', (tester) async {
    await openSheet(tester);
    expect(find.text('어떤 정보가 다른가요?'), findsOneWidget);
    expect(submitButton(tester).onPressed, isNull);

    await tester.tap(find.text('이미 끝났어요'));
    await tester.pump();
    expect(submitButton(tester).onPressed, isNotNull);

    await tester.tap(find.text('알려주기'));
    await tester.pumpAndSettle();
    expect(reports.sent.single, ('run', ReportReason.ended, null));
    expect(find.byType(ReportSheet), findsNothing);
    expect(find.text('알려주셔서 고마워요. 확인 후 24시간 안에 고칠게요'), findsOneWidget);
    expect(prefs.getStringList('report_log'), ['run_20261216']);
  });

  testWidgets('UC-03 오늘 이미 신고한 행사 → 안내만, 제출 버튼 없음', (tester) async {
    await openSheet(
      tester,
      prefsValues: {
        'report_log': ['run_20261216'],
      },
    );
    expect(find.text('오늘 이미 알려주셨어요. 확인하고 있어요'), findsOneWidget);
    expect(find.text('알려주기'), findsNothing);
  });

  testWidgets('어제 기록은 무시하고, 새로 쓸 때 지움', (tester) async {
    await openSheet(
      tester,
      prefsValues: {
        'report_log': ['run_20261215', 'other_20261215'],
      },
    );
    await tester.tap(find.text('기간이 달라요'));
    await tester.pump();
    await tester.tap(find.text('알려주기'));
    await tester.pumpAndSettle();
    expect(prefs.getStringList('report_log'), ['run_20261216']);
  });

  testWidgets('기타: 내용을 써야 버튼이 켜지고, 100자에서 멈춤 (UC-04)', (tester) async {
    await openSheet(tester);
    await tester.tap(find.text('기타'));
    await tester.pumpAndSettle();
    expect(find.text('어떤 점이 다른지 알려주세요'), findsOneWidget);
    expect(submitButton(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField), '가' * 120);
    await tester.pump();
    expect(find.text('100/100'), findsOneWidget);
    expect(submitButton(tester).onPressed, isNotNull);

    await tester.tap(find.text('알려주기'));
    await tester.pumpAndSettle();
    expect(reports.sent.single.$3, '가' * 100);
  });

  testWidgets('UC-02 네트워크 오류 → 시트 유지, 선택 유지, 오류 안내', (tester) async {
    await openSheet(tester);
    reports
      ..result = ReportResult.failed
      ..hold = Completer();
    await tester.tap(find.text('장소가 달라요'));
    await tester.pump();
    await tester.tap(find.text('알려주기'));
    await tester.pump();
    // 전송 중: 버튼 안 인디케이터, 다시 누를 수 없음
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(submitButton(tester).onPressed, isNull);

    reports.hold!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(ReportSheet), findsOneWidget);
    expect(find.text('연결이 불안정해요. 다시 시도해 주세요'), findsOneWidget);
    expect(
      tester
          .widget<RadioGroup<ReportReason>>(
            find.byType(RadioGroup<ReportReason>),
          )
          .groupValue,
      ReportReason.place,
    );
    expect(prefs.getStringList('report_log'), isNull);
  });

  testWidgets('서버가 같은 날 신고라고 거부 → 이미 알려주셨어요', (tester) async {
    await openSheet(tester);
    reports.result = ReportResult.duplicate;
    await tester.tap(find.text('운영 시간이 달라요'));
    await tester.pump();
    await tester.tap(find.text('알려주기'));
    await tester.pumpAndSettle();
    expect(find.text('오늘 이미 알려주셨어요. 확인하고 있어요'), findsOneWidget);
    expect(prefs.getStringList('report_log'), ['run_20261216']);
  });
}
