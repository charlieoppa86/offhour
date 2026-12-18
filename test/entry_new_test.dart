import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/data/calendar_repository.dart';
import 'package:offhour/features/home/home_providers.dart';
import 'package:offhour/shared/widgets/event_list_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 2026-12-18 추가: 입장 방식·입장료 표시와 필터, NEW 배지
EventSummary tagged(
  String id,
  String start,
  String end, {
  EntryType? entry,
  Admission? admission,
}) => EventSummary(
  id: id,
  title: '행사 $id',
  category: EventCategory.popup,
  region: 'seongsu',
  startDate: SeoulTime.parseYmd(start),
  endDate: SeoulTime.parseYmd(end),
  entry: entry,
  admission: admission,
);

void main() {
  test('월 묶음 요약: entry·admission 읽기, 모르는 값은 null', () {
    final e = EventSummary.fromMap(const {
      'id': 'x',
      'title': 't',
      'category': 'popup',
      'region': 'seongsu',
      'startDate': '2026-12-01',
      'endDate': '2026-12-31',
      'entry': 'reservation_preferred',
      'admission': 'free',
    });
    expect(e.entry, EntryType.reservationPreferred);
    expect(e.entry!.allowsWalkIn, isTrue);
    expect(e.admission, Admission.free);
    final unknown = EventSummary.fromMap(const {
      'id': 'y',
      'startDate': '2026-12-01',
      'endDate': '2026-12-31',
      'entry': 'maybe',
    });
    expect(unknown.entry, isNull);
    expect(unknown.admission, isNull);
    expect(EntryType.reservation.allowsWalkIn, isFalse);
  });

  test('NEW: 시작일 포함 3일 동안만 (오늘 12.16)', () {
    bool isNew(String start, [String end = '2026-12-31']) =>
        tagged('a', start, end).isNewOn(testToday);
    expect(isNew('2026-12-16'), isTrue); // 오늘 시작
    expect(isNew('2026-12-14'), isTrue); // 2일 전 시작
    expect(isNew('2026-12-13'), isFalse); // 3일 전 시작
    expect(isNew('2026-12-17'), isFalse); // 아직 시작 전
    expect(isNew('2026-12-14', '2026-12-15'), isFalse); // 이미 끝남
  });

  test('조건: 무료만·예약 없이 (모르는 행사는 빠짐), 둘 다 켜면 둘 다 만족', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(
          months: {
            '2026-12': [
              tagged(
                'free-walk',
                '2026-12-01',
                '2026-12-20',
                admission: Admission.free,
                entry: EntryType.walkIn,
              ),
              tagged(
                'free-resv',
                '2026-12-01',
                '2026-12-21',
                admission: Admission.free,
                entry: EntryType.reservation,
              ),
              tagged(
                'paid-pref',
                '2026-12-01',
                '2026-12-22',
                admission: Admission.paid,
                entry: EntryType.reservationPreferred,
              ),
              tagged('unknown', '2026-12-01', '2026-12-23'),
            ],
          },
        ),
      ],
    );
    addTearDown(c.dispose);
    c.listen(listViewEventsProvider, (_, _) {});
    await c.read(calendarMonthProvider('2026-12').future);
    await pumpEventQueue();
    List<String> ids() =>
        c.read(listViewEventsProvider).requireValue.map((e) => e.id).toList();

    expect(ids(), ['free-walk', 'free-resv', 'paid-pref', 'unknown']);
    final filters = c.read(listFiltersProvider.notifier);
    filters.toggle(ListFilter.free);
    expect(ids(), ['free-walk', 'free-resv']);
    filters.toggle(ListFilter.walkIn);
    expect(ids(), ['free-walk']);
    filters.toggle(ListFilter.free);
    expect(ids(), ['free-walk', 'paid-pref']);
    filters.clear();
    expect(ids().length, 4);
  });

  testWidgets('목록 카드: NEW 배지와 "무료 · 예약 필수", 조건 메뉴로 거르기', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'home_view_mode': 'list',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(
            months: {
              '2026-12': [
                tagged(
                  'new',
                  '2026-12-15',
                  '2026-12-30',
                  admission: Admission.free,
                  entry: EntryType.reservation,
                ),
                tagged('old', '2026-12-01', '2026-12-31'),
              ],
            },
          ),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EventListTile), findsNWidgets(2));
    expect(find.text('NEW'), findsOneWidget);
    expect(find.text('무료 · 예약 필수'), findsOneWidget);

    await tester.tap(find.text('종료 임박순 ▾'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('무료만'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5)); // 메뉴 닫기
    await tester.pumpAndSettle();

    expect(find.byType(EventListTile), findsOneWidget);
    expect(find.text('종료 임박순 · 무료만 ▾'), findsOneWidget);
    expect(find.text('오늘(12월 16일) 열려 있는 팝업 1곳'), findsOneWidget);
  });
}
