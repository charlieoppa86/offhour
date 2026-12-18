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
import 'package:offhour/shared/widgets/save_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

import 'package:offhour/l10n/app_localizations.dart';
import 'package:offhour/l10n/labels.dart';

final _dec = {
  '2026-12': [
    // 오늘(16일) 포함, 팝업
    ev('a', '2026-12-10', '2026-12-18'),
    // 다음 달까지 이어짐, 팝업
    ev('b', '2026-12-15', '2027-01-05'),
    // 전시 (홈은 팝업 탭이 기본이라 전시 탭을 골라야 보임)
    ev('x', '2026-12-28', '2026-12-30', category: EventCategory.exhibition),
    // 지난 행사
    ev('c', '2026-12-01', '2026-12-03', region: 'hongdae'),
  ],
};

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    // 기본은 리스트 보기라 캘린더 테스트는 캘린더 보기로 고정
    SharedPreferences.setMockInitialValues({'home_view_mode': 'calendar'});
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
    final day16 = DateTime.utc(2026, 12, 16); // 팝업 a·b 2 → 전시 0
    final day30 = DateTime.utc(2026, 12, 30); // 팝업 b 1 → 전시 x 1 (숫자 그대로)
    final day4 = DateTime.utc(2026, 12, 4); // 0 → 계속 0

    final notified = <DateTime, int>{day16: 0, day30: 0, day4: 0};
    for (final d in notified.keys) {
      c.listen(dayCountProvider(d), (_, _) => notified[d] = notified[d]! + 1);
    }
    expect(c.read(dayCountProvider(day16)), 2); // 기본 팝업 탭

    c.read(categoryFilterProvider.notifier).set(CategoryFilter.exhibition);
    await pumpEventQueue();
    expect(c.read(dayCountProvider(day16)), 0);
    expect(c.read(dayCountProvider(day30)), 1);
    expect(notified, {day16: 1, day30: 0, day4: 0});
  });

  test('그날 목록: 운영 중 + 필터, 종료일 가까운 순', () async {
    final c = container();
    // Riverpod 3는 구독자가 없는 provider를 일시정지하므로 먼저 구독합니다.
    c.listen(calendarMonthProvider('2026-12'), (_, _) {});
    await c.read(calendarMonthProvider('2026-12').future);
    final day = c
        .read(dayEventsProvider(DateTime.utc(2026, 12, 16)))
        .requireValue;
    expect(day.map((e) => e.id), ['a', 'b']); // 팝업 탭
    c.read(categoryFilterProvider.notifier).set(CategoryFilter.exhibition);
    await pumpEventQueue();
    expect(
      c
          .read(dayEventsProvider(DateTime.utc(2026, 12, 30)))
          .requireValue
          .map((e) => e.id),
      ['x'],
    );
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

    // 날짜 아래에 그날 볼 수 있는 행사 수: 16일은 2, 없는 날(7일)은 표시 없음
    Finder countOf(int day, String text) => find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is DayCell && w.day == DateTime.utc(2026, 12, day),
      ),
      matching: find.text(text),
    );
    expect(countOf(16, '2'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is DayCell && w.day == DateTime.utc(2026, 12, 7),
        ),
        matching: find.byType(Text),
      ),
      findsOneWidget, // 날짜 숫자 "7"만
    );
    expect(DayCell.countLabel(120), '99+');
    expect(tester.getSize(find.byType(DayCell).first).height, DayCell.height);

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

  group('날짜별 목록 시트 (SCR-004)', () {
    late FakeSaves saves;

    Future<void> openApp(WidgetTester tester) async {
      saves = FakeSaves();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(
              prefs..setBool('onboarding_done', true),
            ),
            ...fakeBackend(months: _dec, saves: saves),
          ],
          child: const OffhourApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tapDay(WidgetTester tester, int day) async {
      await tester.tap(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is DayCell && w.day == DateTime.utc(2026, 12, day),
          ),
          matching: find.byType(InkWell),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('찜 토스트는 시트 위에 뜨고, 해제하면 되돌리기', (tester) async {
      await openApp(tester);
      await tapDay(tester, 16);

      final hearts = find.descendant(
        of: find.byType(DaySheet),
        matching: find.byType(SaveButton),
      );
      expect(hearts, findsNWidgets(2));

      // a는 18일 종료(이틀 남음) → 서두르라는 문구
      await tester.tap(hearts.first);
      await tester.pump();
      final toast = find.descendant(
        of: find.byType(DaySheet),
        matching: find.text('찜했어요. 곧 끝나니 서둘러 주세요'),
      );
      expect(toast, findsOneWidget);
      expect(saves.ids, {'a'});

      await tester.tap(hearts.first);
      await tester.pump();
      expect(find.text('찜을 취소했어요'), findsOneWidget);
      expect(saves.ids, isEmpty);
      await tester.pump(const Duration(milliseconds: 500)); // 토스트가 다 올라온 뒤 탭

      await tester.tap(find.text('되돌리기'));
      await tester.pump();
      expect(saves.ids, {'a'});
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });

    testWidgets('지난 날짜는 개수 없이 안내만', (tester) async {
      await openApp(tester);
      await tapDay(tester, 10);
      expect(find.text('12월 10일 (목)'), findsOneWidget);
      expect(find.text('지난 날짜예요. 오늘 이후 날짜를 골라 주세요'), findsOneWidget);
      expect(find.byType(EventListTile), findsNothing);
    });

    testWidgets('빈 날: 종류에 맞는 조사 + 필터 요약', (tester) async {
      await openApp(tester);
      await tester.tap(find.text('전시'));
      await tester.pumpAndSettle();
      await tapDay(tester, 16); // 16일은 팝업(a·b)만 있음
      expect(find.text('12월 16일 (수) · 0곳'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(DaySheet), matching: find.text('전시')),
        findsOneWidget,
      );
      expect(find.text('이 날은 열린 전시가 없어요'), findsOneWidget);
    });
  });

  test('지역 요약: 0·1·2·3곳 이상, 순서는 지역 목록 순 (한국어·영어)', () {
    final ko = lookupAppLocalizations(const Locale('ko'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(regionsSummary(ko, const []), '전체 지역');
    expect(regionsSummary(ko, const ['yongsan']), '용산');
    expect(regionsSummary(ko, const ['yongsan', 'seongsu']), '성수, 용산');
    expect(
      regionsSummary(ko, const ['gangnam', 'hongdae', 'seongsu']),
      '성수 외 2곳',
    );
    expect(
      regionsSummary(en, const ['gangnam', 'hongdae', 'seongsu']),
      'Seongsu +2',
    );
  });
}
