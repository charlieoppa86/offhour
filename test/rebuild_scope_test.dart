import 'dart:async';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/data/calendar_repository.dart';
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

  test('기간 계산: 이번 주말·이번 주·이번 달 (오늘 수요일)', () {
    final r = listRange(testToday, ListPeriod.weekend);
    expect(
      (r.from, r.to),
      (DateTime.utc(2026, 12, 19), DateTime.utc(2026, 12, 20)),
    );
    expect(
      listRange(testToday, ListPeriod.week).to,
      DateTime.utc(2026, 12, 20),
    );
    expect(
      listRange(testToday, ListPeriod.month).to,
      DateTime.utc(2026, 12, 31),
    );
    // 일요일이면 주말 = 오늘만
    final sun = DateTime.utc(2026, 12, 20);
    final s = listRange(sun, ListPeriod.weekend);
    expect((s.from, s.to), (sun, sun));
  });

  test('월말에 이번 주가 다음 달로 넘어가면 두 달 묶음을 읽음', () {
    final r = listRange(DateTime.utc(2026, 12, 29), ListPeriod.week);
    expect(monthsInRange(r.from, r.to), ['2026-12', '2027-01']);
  });
}
