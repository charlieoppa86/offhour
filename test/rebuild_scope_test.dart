import 'dart:async';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:offhour/data/calendar_repository.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/home/calendar_providers.dart';
import 'package:offhour/features/home/home_providers.dart';
import 'package:offhour/features/saves/saves_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// docs/architecture.md 2절의 "바뀐 값만 알림" 설계를 확인합니다.
void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('찜 하나를 바꾸면 그 행사의 isSaved만 알림 (다른 하트는 그대로)', () async {
    final saved = StreamController<ISet<String>>();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(savedIds: saved.stream),
      ],
    );
    addTearDown(c.dispose);

    var aCount = 0, bCount = 0;
    c.listen(isSavedProvider('a'), (_, _) => aCount++);
    c.listen(isSavedProvider('b'), (_, _) => bCount++);

    saved.add(const ISetConst({}));
    await c.read(savedIdsProvider.future);
    aCount = bCount = 0;

    saved.add({'a'}.lock); // a 찜
    await pumpEventQueue();
    expect(c.read(isSavedProvider('a')), isTrue);
    expect((aCount, bCount), (1, 0));

    saved.add({'a', 'c'}.lock); // 다른 행사 c 찜 → a·b 모두 그대로
    await pumpEventQueue();
    expect((aCount, bCount), (1, 0));
  });

  test('리스트 결과가 같으면 알림 없음 (값 비교 IList)', () async {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(
          months: {
            '2026-12': [ev('a', '2026-12-01', '2026-12-18')],
          },
        ),
      ],
    );
    addTearDown(c.dispose);

    var listNotified = 0, countNotified = 0;
    c.listen(listViewEventsProvider, (_, _) => listNotified++);
    c.listen(
      listViewEventsProvider.select((a) => a.value?.length),
      (_, _) => countNotified++,
    );
    await c.read(calendarMonthProvider('2026-12').future);
    await pumpEventQueue();
    listNotified = countNotified = 0;

    // 행사가 1개라 정렬을 바꿔도 결과가 같음 → 리스트·개수 모두 알림 없음
    c.read(listSortProvider.notifier).set(ListSort.newest);
    await pumpEventQueue();
    expect((listNotified, countNotified), (0, 0));
  });

  test('상설 전시(제목 "상설" 또는 1년 이상)는 어떤 정렬에서도 맨 아래', () async {
    EventSummary ex(String id, String title, String start, String end) =>
        EventSummary(
          id: id,
          title: title,
          category: EventCategory.exhibition,
          region: 'seongsu',
          startDate: SeoulTime.parseYmd(start),
          endDate: SeoulTime.parseYmd(end),
        );
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(
          months: {
            '2026-12': [
              ex('long', '국립 기증관', '2024-01-12', '2026-12-17'), // 1년 이상, 곧 끝남
              ex('perm', '[상설] 외규장각 의궤실', '2026-12-01', '2026-12-20'),
              ex('a', '겨울 기획전', '2026-12-01', '2026-12-25'),
              ev('p', '2026-12-10', '2026-12-30'), // 팝업은 길어도 상설 아님
            ],
          },
        ),
      ],
    );
    addTearDown(c.dispose);
    c.read(categoryFilterProvider.notifier).set(CategoryFilter.exhibition);
    // 구독해 두어야 월 묶음이 로딩 중에 정리되지 않음
    c.listen(listViewEventsProvider, (_, _) {});
    c.listen(dayEventsProvider(testToday), (_, _) {});
    await c.read(calendarMonthProvider('2026-12').future);
    await pumpEventQueue();
    List<String> ids() =>
        c.read(listViewEventsProvider).requireValue.map((e) => e.id).toList();

    expect(ids(), ['a', 'long', 'perm']); // 종료 임박순, 상설 둘은 맨 아래 (팝업 p는 전시 탭에 없음)
    c.read(listSortProvider.notifier).set(ListSort.newest);
    await pumpEventQueue();
    expect(ids().sublist(1), ['perm', 'long']);
    expect(c.read(dayEventsProvider(testToday)).requireValue.last.id, 'perm');
  });

  test('고른 날 범위: 하루·이번 주말 (오늘 수요일)', () {
    final r = listRange(testToday, const ListDay.weekend());
    expect(
      (r.from, r.to),
      (DateTime.utc(2026, 12, 19), DateTime.utc(2026, 12, 20)),
    );
    final d = DateTime.utc(2026, 12, 22);
    final one = listRange(testToday, ListDay.on(d));
    expect((one.from, one.to), (d, d));
    // 토요일이면 오늘~내일, 일요일이면 오늘만
    final sat = DateTime.utc(2026, 12, 19);
    final s = weekendRange(sat);
    expect((s.from, s.to), (sat, DateTime.utc(2026, 12, 20)));
    final sun = DateTime.utc(2026, 12, 20);
    final u = weekendRange(sun);
    expect((u.from, u.to), (sun, sun));
  });

  test('월말 주말이 다음 달로 넘어가면 두 달 묶음을 읽음', () {
    final r = weekendRange(DateTime.utc(2027, 1, 28)); // 목 → 1.30~31
    expect(monthsInRange(r.from, r.to), ['2027-01']);
    final m = weekendRange(DateTime.utc(2026, 10, 29)); // 목 → 10.31~11.1
    expect(monthsInRange(m.from, m.to), ['2026-10', '2026-11']);
  });

  test('날짜 띠: 오늘부터 2주, 기본 선택은 오늘, 종류 탭 기본은 팝업', () {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(),
      ],
    );
    addTearDown(c.dispose);
    final days = c.read(listStripDaysProvider);
    expect(days.length, listStripDays);
    expect((days.first, days.last), (testToday, DateTime.utc(2026, 12, 29)));
    expect(c.read(listDayProvider), ListDay.on(testToday));
    expect(c.read(categoryFilterProvider), CategoryFilter.popup);
  });

  test('날짜를 바꾸면 그 칸·주말 칸의 선택 여부만 바뀜, 숫자는 그대로', () async {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...fakeBackend(
          months: {
            '2026-12': [
              ev('a', '2026-12-01', '2026-12-18'), // 주말 전에 끝남
              ev('b', '2026-12-19', '2026-12-19'), // 토요일 하루
              ev('c', '2026-12-10', '2026-12-31'),
            ],
          },
        ),
      ],
    );
    addTearDown(c.dispose);
    c.listen(calendarMonthProvider('2026-12'), (_, _) {});
    await c.read(calendarMonthProvider('2026-12').future);

    var weekendCount = 0, weekendSelected = 0, todaySelected = 0;
    c.listen(weekendCountProvider, (_, _) => weekendCount++);
    c.listen(
      listDayProvider.select((d) => d.isWeekend),
      (_, _) => weekendSelected++,
    );
    c.listen(
      listDayProvider.select((d) => d.date == testToday),
      (_, _) => todaySelected++,
    );
    expect(c.read(weekendCountProvider), 2); // b, c
    expect(c.read(dayCountProvider(testToday)), 2); // a, c

    c
        .read(listDayProvider.notifier)
        .set(ListDay.on(DateTime.utc(2026, 12, 17)));
    await pumpEventQueue();
    expect((weekendCount, weekendSelected, todaySelected), (0, 0, 1));

    c.read(listDayProvider.notifier).set(const ListDay.weekend());
    c.listen(listViewEventsProvider, (_, _) {});
    await pumpEventQueue();
    expect((weekendCount, weekendSelected), (0, 1));
    expect(c.read(listViewEventsProvider).requireValue.map((e) => e.id), [
      'b',
      'c',
    ]);
  });
}
