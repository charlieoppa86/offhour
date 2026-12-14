import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/calendar_repository.dart';
import '../../data/event_summary.dart';

// ── 홈 화면 설정값 ───────────────────────────────────────────────
// 값마다 provider를 따로 둡니다. 기간 칩은 기간만, 정렬은 정렬만 구독하므로
// 하나를 바꿔도 다른 칩·버튼은 다시 그려지지 않습니다.

enum HomeView { calendar, list }

enum CategoryFilter {
  all('전체'),
  exhibition('전시'),
  popup('팝업');

  const CategoryFilter(this.label);
  final String label;

  bool matches(EventCategory c) => switch (this) {
    CategoryFilter.all => true,
    CategoryFilter.exhibition => c == EventCategory.exhibition,
    CategoryFilter.popup => c == EventCategory.popup,
  };
}

enum ListPeriod {
  today('오늘'),
  weekend('이번 주말'),
  week('이번 주'),
  month('이번 달');

  const ListPeriod(this.label);
  final String label;
}

enum ListSort {
  ending('종료 임박순'),
  newest('새로 열린 순');

  const ListSort(this.label);
  final String label;
}

/// 기기 저장소(LS)에 enum 하나를 저장·복원하는 Notifier.
class PrefEnumNotifier<T extends Enum> extends Notifier<T> {
  PrefEnumNotifier(this._key, this._values, this._fallback);
  final String _key;
  final List<T> _values;
  final T _fallback;

  @override
  T build() {
    final saved = ref.read(sharedPreferencesProvider).getString(_key);
    return _values.firstWhere((v) => v.name == saved, orElse: () => _fallback);
  }

  void set(T value) {
    if (value == state) return;
    state = value;
    ref.read(sharedPreferencesProvider).setString(_key, value.name);
  }
}

/// LS-12 홈 보기. TODO(RC-01): 값이 없으면 원격 설정 home_default_view
final homeViewProvider = NotifierProvider<PrefEnumNotifier<HomeView>, HomeView>(
  () => PrefEnumNotifier(
    LocalKeys.homeViewMode,
    HomeView.values,
    HomeView.calendar,
  ),
);

/// LS-03 종류 필터
final categoryFilterProvider =
    NotifierProvider<PrefEnumNotifier<CategoryFilter>, CategoryFilter>(
      () => PrefEnumNotifier(
        LocalKeys.selectedCategory,
        CategoryFilter.values,
        CategoryFilter.all,
      ),
    );

/// LS-13 리스트 기간
final listPeriodProvider =
    NotifierProvider<PrefEnumNotifier<ListPeriod>, ListPeriod>(
      () => PrefEnumNotifier(
        LocalKeys.listPeriod,
        ListPeriod.values,
        ListPeriod.week,
      ),
    );

/// LS-14 리스트 정렬
final listSortProvider = NotifierProvider<PrefEnumNotifier<ListSort>, ListSort>(
  () => PrefEnumNotifier(LocalKeys.listSort, ListSort.values, ListSort.ending),
);

/// LS-02 선택 지역 (빈 집합 = 전체 지역)
final selectedRegionsProvider =
    NotifierProvider<SelectedRegionsNotifier, ISet<String>>(
      SelectedRegionsNotifier.new,
    );

class SelectedRegionsNotifier extends Notifier<ISet<String>> {
  @override
  ISet<String> build() =>
      (ref
                  .read(sharedPreferencesProvider)
                  .getStringList(LocalKeys.selectedRegions) ??
              const [])
          .toISet();

  void set(ISet<String> regions) {
    if (regions == state) return;
    state = regions;
    ref
        .read(sharedPreferencesProvider)
        .setStringList(LocalKeys.selectedRegions, regions.toList());
  }
}

// ── 리스트 보기 데이터 (API-005) ────────────────────────────────

/// 기간 [from, to] (둘 다 포함, UTC 자정). 시작은 항상 오늘.
({DateTime from, DateTime to}) listRange(DateTime today, ListPeriod period) {
  final wd = today.weekday; // 월=1 … 일=7
  DateTime plus(int d) => today.add(Duration(days: d));
  return switch (period) {
    ListPeriod.today => (from: today, to: today),
    ListPeriod.weekend =>
      wd == DateTime.sunday
          ? (from: today, to: today)
          : (
              from: plus(DateTime.saturday - wd),
              to: plus(DateTime.sunday - wd),
            ),
    ListPeriod.week => (from: today, to: plus(DateTime.sunday - wd)),
    ListPeriod.month => (
      from: today,
      to: DateTime.utc(today.year, today.month + 1, 0),
    ),
  };
}

/// 기간이 걸친 달 목록. 월말에 "이번 주"가 다음 달로 넘어가면 다음 달 묶음도 읽습니다.
List<String> monthsInRange(DateTime from, DateTime to) =>
    {SeoulTime.monthKey(from), SeoulTime.monthKey(to)}.toList();

/// 리스트 보기에 보여줄 행사 (필터·기간·정렬 적용).
///
/// 결과가 IList(값 비교)라서, 정렬·필터를 다시 계산해도 결과가 같으면
/// 리스트 위젯은 다시 그려지지 않습니다.
final listViewEventsProvider = Provider<AsyncValue<IList<EventSummary>>>((ref) {
  final today = ref.watch(todayProvider);
  final period = ref.watch(listPeriodProvider);
  final sort = ref.watch(listSortProvider);
  final category = ref.watch(categoryFilterProvider);
  final regions = ref.watch(selectedRegionsProvider);
  final range = listRange(today, period);

  final bundles = [
    for (final m in monthsInRange(range.from, range.to))
      ref.watch(calendarMonthProvider(m)),
  ];
  final error = bundles.where((b) => b.hasError && !b.hasValue).firstOrNull;
  if (error != null) return AsyncError(error.error!, error.stackTrace!);
  if (bundles.any((b) => !b.hasValue)) return const AsyncLoading();

  final byId = <String, EventSummary>{
    for (final b in bundles)
      for (final e in b.requireValue) e.id: e,
  };
  final list =
      byId.values
          .where(
            (e) =>
                !e.endDate.isBefore(today) &&
                e.overlaps(range.from, range.to) &&
                category.matches(e.category) &&
                (regions.isEmpty || regions.contains(e.region)),
          )
          .toList()
        // 상설 전시는 어떤 정렬에서도 맨 아래
        ..sort((a, b) {
          final p = EventSummary.permanentLast(a, b);
          if (p != 0) return p;
          switch (sort) {
            case ListSort.ending:
              final c = a.endDate.compareTo(b.endDate);
              return c != 0 ? c : a.title.compareTo(b.title);
            case ListSort.newest:
              final c = b.startDate.compareTo(a.startDate);
              return c != 0 ? c : a.endDate.compareTo(b.endDate);
          }
        });
  return AsyncData(list.lock);
});
