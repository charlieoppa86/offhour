import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/calendar_repository.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/home/calendar_providers.dart';
import 'package:offhour/features/home/home_providers.dart';
import 'package:offhour/features/home/widgets/calendar_view.dart';
import 'package:offhour/features/home/widgets/day_sheet.dart';
import 'package:offhour/shared/widgets/event_list_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

final _dec = {
  '2026-12': [
    // 오늘(16일) 포함, 팝업
    ev('a', '2026-12-10', '2026-12-18'),
    // 다음 달까지 이어짐, 전시
    ev('b', '2026-12-15', '2027-01-05', category: EventCategory.exhibition),
    // 지난 행사
    ev('c', '2026-12-01', '2026-12-03', region: 'hongdae'),
  ],
};

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(months: _dec),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('날짜별 행사 수: 기간이 겹치는 날만 셈 (달을 넘는 행사는 이 달 끝까지)', () async {
    final c = container();
    // Riverpod 3는 구독자가 없는 provider를 일시정지하므로 먼저 구독합니다.
    c.listen(calendarMonthProvider('2026-12'), (_, _) {});
    await c.read(calendarMonthProvider('2026-12').future);
    final counts = c.read(monthDayCountsProvider('2026-12')).requireValue;
    expect(counts.length, 31);
    expect(counts[0], 1); // 1일: c
    expect(counts[3], 0); // 4일: 없음
    expect(counts[15], 2); // 16일: a, b
    expect(counts[30], 1); // 31일: b
  });

  test('필터를 바꿔도 숫자가 그대로인 날짜 칸은 알림 없음', () async {
    final c = container();
    // Riverpod 3는 구독자가 없는 provider를 일시정지하므로 먼저 구독합니다.
    c.listen(calendarMonthProvider('2026-12'), (_, _) {});
    await c.read(calendarMonthProvider('2026-12').future);
    final day16 = DateTime.utc(2026, 12, 16); // a(팝업)+b(전시) → 팝업만이면 1
    final day30 = DateTime.utc(2026, 12, 30); // b(전시)만 → 팝업만이면 0
    final day4 = DateTime.utc(2026, 12, 4); // 0 → 계속 0

    final notified = <DateTime, int>{day16: 0, day30: 0, day4: 0};
    for (final d in notified.keys) {
      c.listen(dayCountProvider(d), (_, _) => notified[d] = notified[d]! + 1);
    }
    expect(c.read(dayCountProvider(day16)), 2);

    c.read(categoryFilterProvider.notifier).set(CategoryFilter.popup);
    await pumpEventQueue();
    expect(c.read(dayCountProvider(day16)), 1);
    expect(notified, {day16: 1, day30: 1, day4: 0});
  });

  test('그날 목록: 운영 중 + 필터, 종료일 가까운 순', () async {
    final c = container();
    // Riverpod 3는 구독자가 없는 provider를 일시정지하므로 먼저 구독합니다.
    c.listen(calendarMonthProvider('2026-12'), (_, _) {});
    await c.read(calendarMonthProvider('2026-12').future);
    final day = c
        .read(dayEventsProvider(DateTime.utc(2026, 12, 16)))
        .requireValue;
    expect(day.map((e) => e.id), ['a', 'b']);
  });

  test('달 이동: 이전·다음·오늘', () {
    final c = container();
    final n = c.read(focusedMonthProvider.notifier);
    expect(c.read(focusedMonthProvider), DateTime.utc(2026, 12));
    n.next();
    expect(c.read(focusedMonthProvider), DateTime.utc(2027));
    n.previous();
    n.previous();
    expect(c.read(focusedMonthProvider), DateTime.utc(2026, 11));
    n.goToday();
    expect(c.read(focusedMonthProvider), DateTime.utc(2026, 12));
  });

  testWidgets('캘린더 화면: 달 제목·행사 수 → 날짜 탭하면 시트', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(
            prefs..setBool('onboarding_done', true),
          ),
          ...fakeBackend(months: _dec),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2026년 12월'), findsOneWidget);
    expect(find.text('오늘'), findsNothing); // 이번 달이면 "오늘" 버튼 없음
    expect(find.byType(DayCell), findsNWidgets(31));

    await tester.tap(find.bySemanticsLabel('12월 16일, 행사 2곳'));
    await tester.pumpAndSettle();
    expect(find.byType(DaySheet), findsOneWidget);
    expect(find.text('12월 16일 (수) · 2곳'), findsOneWidget);
    expect(find.byType(EventListTile), findsNWidgets(2));

    // 다음 달로 넘기면 "오늘" 버튼
    Navigator.of(tester.element(find.byType(DaySheet))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('다음 달'));
    await tester.pumpAndSettle();
    expect(find.text('2027년 1월'), findsOneWidget);
    expect(find.text('오늘'), findsOneWidget);
  });
}
