import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/calendar_repository.dart';
import '../../data/event_summary.dart';
import 'home_providers.dart';

/// 캘린더 보기 상태 (SCR-003 C-05·C-06, SCR-004).
///
/// 구독 단위 (docs/architecture.md 3절 구독 지도):
///   MonthHeader ........ focusedMonthProvider
///   DayCell(날짜) ....... dayCountProvider(날짜) · openedDayProvider.select(그 날짜인지)
///   DaySheet ........... dayEventsProvider(날짜)
/// 필터를 바꿔도 행사 수가 그대로인 날짜 칸은 다시 그려지지 않습니다.

/// 표시 중인 달 (그 달 1일, UTC). 보기를 리스트로 바꿨다 돌아와도 기억합니다.
final focusedMonthProvider = NotifierProvider<FocusedMonthNotifier, DateTime>(
  FocusedMonthNotifier.new,
);

class FocusedMonthNotifier extends Notifier<DateTime> {
  static DateTime firstOf(DateTime d) => DateTime.utc(d.year, d.month);

  @override
  DateTime build() => firstOf(ref.read(todayProvider));

  void set(DateTime month) => state = firstOf(month);
  void previous() => state = DateTime.utc(state.year, state.month - 1);
  void next() => state = DateTime.utc(state.year, state.month + 1);
  void goToday() => state = firstOf(ref.read(todayProvider));
}

/// 날짜별 목록 시트를 연 날짜 (칸 테두리 표시용). 시트가 닫히면 null.
final openedDayProvider = NotifierProvider<OpenedDayNotifier, DateTime?>(
  OpenedDayNotifier.new,
);

class OpenedDayNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void set(DateTime? day) => state = day;
}

/// 그 달 묶음에 종류·지역 필터를 적용한 행사 (API-001 앱 처리).
/// 다른 달 날짜는 칸에 표시하지 않으므로(DESIGN 8-3) 달마다 묶음 1개만 읽습니다.
final filteredMonthEventsProvider =
    Provider.family<AsyncValue<IList<EventSummary>>, String>((ref, month) {
      final category = ref.watch(categoryFilterProvider);
      final regions = ref.watch(selectedRegionsProvider);
      final genre = ref.watch(genreFilterProvider);
      return ref
          .watch(calendarMonthProvider(month))
          .whenData(
            (events) => events
                .where(
                  (e) =>
                      category.matches(e.category) &&
                      (regions.isEmpty || regions.contains(e.region)) &&
                      matchesGenre(genre, e),
                )
                .toIList(),
          );
    });

/// 그 달 날짜별 운영 중 행사 수. 인덱스 = 일(day) - 1.
final monthDayCountsProvider = Provider.family<AsyncValue<IList<int>>, String>((
  ref,
  month,
) {
  return ref.watch(filteredMonthEventsProvider(month)).whenData((events) {
    final first = SeoulTime.parseYmd('$month-01');
    final daysInMonth = DateTime.utc(first.year, first.month + 1, 0).day;
    final last = DateTime.utc(first.year, first.month, daysInMonth);
    final counts = List<int>.filled(daysInMonth, 0);
    for (final e in events) {
      if (e.endDate.isBefore(first) || e.startDate.isAfter(last)) continue;
      final from = e.startDate.isBefore(first) ? 1 : e.startDate.day;
      final to = e.endDate.isAfter(last) ? daysInMonth : e.endDate.day;
      for (var d = from; d <= to; d++) {
        counts[d - 1]++;
      }
    }
    return counts.lock;
  });
});

/// 날짜 칸 하나의 행사 수 (로딩 중이면 null).
/// 칸은 이 값만 구독하므로 **자기 숫자가 바뀔 때만** 다시 그려집니다.
final dayCountProvider = Provider.family<int?, DateTime>((ref, day) {
  return ref.watch(
    monthDayCountsProvider(SeoulTime.monthKey(day))
        .select((a) => a.value?[day.day - 1]),
  );
});

/// 그 달에 필터에 맞는 행사가 하나도 없는지 (빈 상태 문구용).
final monthIsEmptyProvider = Provider.family<bool, String>((ref, month) {
  return ref.watch(
    filteredMonthEventsProvider(month).select((a) => a.value?.isEmpty ?? false),
  );
});

/// SCR-004 그날 운영 중 + 필터에 맞는 행사. 정렬: 상설 전시는 맨 아래 → 종료일 가까운 순 → 이름순.
final dayEventsProvider =
    Provider.family<AsyncValue<IList<EventSummary>>, DateTime>((ref, day) {
      return ref
          .watch(filteredMonthEventsProvider(SeoulTime.monthKey(day)))
          .whenData(
            (events) =>
                (events.where((e) => e.isOpenOn(day)).toList()..sort((a, b) {
                      final p = EventSummary.permanentLast(a, b);
                      if (p != 0) return p;
                      final c = a.endDate.compareTo(b.endDate);
                      return c != 0 ? c : a.title.compareTo(b.title);
                    }))
                    .lock,
          );
    });

/// 날짜 띠 "주말" 칸의 행사 수: 이번 주말(토·일) 중 하루라도 열린 곳 (로딩 중이면 null).
/// 날짜 칸은 [dayCountProvider]를 그대로 씁니다.
final weekendCountProvider = Provider<int?>((ref) {
  final today = ref.watch(todayProvider);
  final range = weekendRange(today);
  final ids = <String>{};
  for (final m in monthsInRange(range.from, range.to)) {
    final events = ref.watch(filteredMonthEventsProvider(m)).value;
    if (events == null) return null;
    for (final e in events) {
      if (e.overlaps(range.from, range.to)) ids.add(e.id);
    }
  }
  return ids.length;
});
