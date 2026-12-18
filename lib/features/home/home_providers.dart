import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/calendar_repository.dart';
import '../../data/event_summary.dart';

// ── 홈 화면 설정값 ───────────────────────────────────────────────
// 값마다 provider를 따로 둡니다. 날짜 띠는 고른 날만, 정렬은 정렬만 구독하므로
// 하나를 바꿔도 다른 칸·버튼은 다시 그려지지 않습니다.

enum HomeView { calendar, list }

/// 종류 탭 (C-03). 팝업이 앱의 중심이라 팝업이 먼저, "전체"는 없음 (찜한 곳이 모두 함께 보여 줌).
enum CategoryFilter {
  popup('팝업', '팝업이'),
  exhibition('전시', '전시가'),
  fair('박람회', '박람회가');

  const CategoryFilter(this.label, this.subject);
  final String label;

  /// 주격 조사를 붙인 이름 ("팝업이", "전시가")
  final String subject;

  bool matches(EventCategory c) => switch (this) {
    CategoryFilter.exhibition => c == EventCategory.exhibition,
    CategoryFilter.popup => c == EventCategory.popup,
    CategoryFilter.fair => c == EventCategory.fair,
  };
}

/// 리스트 보기에서 고른 날 (C-11 날짜 띠): 하루, 또는 이번 주말(토·일).
@immutable
class ListDay {
  const ListDay.on(DateTime this.date);
  const ListDay.weekend() : date = null;

  /// null이면 이번 주말
  final DateTime? date;
  bool get isWeekend => date == null;

  @override
  bool operator ==(Object other) => other is ListDay && other.date == date;

  @override
  int get hashCode => date.hashCode;
}

enum ListSort {
  ending('종료 임박순'),
  newest('새로 열린 순');

  const ListSort(this.label);
  final String label;
}

/// 리스트 보기 조건 (2026-12-18). 입장료·입장 방식을 모르는 행사는 조건을 켜면 빠집니다.
enum ListFilter {
  free('무료만'),
  walkIn('예약 없이 가능');

  const ListFilter(this.label);
  final String label;

  bool matches(EventSummary e) => switch (this) {
    ListFilter.free => e.admission == Admission.free,
    ListFilter.walkIn => e.entry?.allowsWalkIn ?? false,
  };
}

/// 켠 조건. 저장하지 않아 앱을 다시 열면 꺼진 상태로 시작합니다 (조건을 잊고 목록이 적다고 느끼지 않게).
final listFiltersProvider =
    NotifierProvider<ListFiltersNotifier, ISet<ListFilter>>(
      ListFiltersNotifier.new,
    );

class ListFiltersNotifier extends Notifier<ISet<ListFilter>> {
  @override
  ISet<ListFilter> build() => const ISetConst({});

  void toggle(ListFilter f) =>
      state = state.contains(f) ? state.remove(f) : state.add(f);

  void clear() => state = const ISetConst({});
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

/// LS-12 홈 보기. 처음에는 리스트 보기로 시작하고(2026-12-15), 사용자가 바꾸면 그 보기를 기억합니다.
/// TODO(RC-01): 값이 없으면 원격 설정 home_default_view
final homeViewProvider = NotifierProvider<PrefEnumNotifier<HomeView>, HomeView>(
  () =>
      PrefEnumNotifier(LocalKeys.homeViewMode, HomeView.values, HomeView.list),
);

/// 종류 탭. 저장하지 않아 앱을 열 때마다 팝업부터 보입니다 (전시는 원할 때 탭으로).
final categoryFilterProvider =
    NotifierProvider<CategoryFilterNotifier, CategoryFilter>(
      CategoryFilterNotifier.new,
    );

class CategoryFilterNotifier extends Notifier<CategoryFilter> {
  @override
  CategoryFilter build() => CategoryFilter.popup;

  void set(CategoryFilter value) => state = value;
}

/// 날짜 띠에 보이는 날 수 (오늘부터 2주)
const listStripDays = 14;

/// 리스트 보기에서 고른 날. 저장하지 않고 기본은 오늘이며, 자정이 지나면 오늘로 돌아갑니다.
final listDayProvider = NotifierProvider<ListDayNotifier, ListDay>(
  ListDayNotifier.new,
);

class ListDayNotifier extends Notifier<ListDay> {
  @override
  ListDay build() => ListDay.on(ref.watch(todayProvider));

  void set(ListDay day) => state = day;
}

/// 날짜 띠의 날들: 오늘부터 [listStripDays]일 (자정에 한 번만 바뀜)
final listStripDaysProvider = Provider<IList<DateTime>>((ref) {
  final today = ref.watch(todayProvider);
  return [for (var i = 0; i < listStripDays; i++) today.add(Duration(days: i))]
      .lock;
});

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

/// 이번 주말 [토, 일]. 토요일이면 오늘~내일, 일요일이면 오늘만.
({DateTime from, DateTime to}) weekendRange(DateTime today) {
  final wd = today.weekday; // 월=1 … 일=7
  if (wd == DateTime.sunday) return (from: today, to: today);
  return (
    from: today.add(Duration(days: DateTime.saturday - wd)),
    to: today.add(Duration(days: DateTime.sunday - wd)),
  );
}

/// 고른 날의 범위 [from, to] (둘 다 포함, UTC 자정)
({DateTime from, DateTime to}) listRange(DateTime today, ListDay day) =>
    day.isWeekend ? weekendRange(today) : (from: day.date!, to: day.date!);

/// 기간이 걸친 달 목록. 월말 주말이 다음 달로 넘어가면 다음 달 묶음도 읽습니다.
List<String> monthsInRange(DateTime from, DateTime to) =>
    {SeoulTime.monthKey(from), SeoulTime.monthKey(to)}.toList();

/// 리스트 보기에 보여줄 행사 (종류·지역·고른 날·정렬 적용).
///
/// 결과가 IList(값 비교)라서, 정렬·필터를 다시 계산해도 결과가 같으면
/// 리스트 위젯은 다시 그려지지 않습니다.
final listViewEventsProvider = Provider<AsyncValue<IList<EventSummary>>>((ref) {
  final today = ref.watch(todayProvider);
  final day = ref.watch(listDayProvider);
  final sort = ref.watch(listSortProvider);
  final category = ref.watch(categoryFilterProvider);
  final regions = ref.watch(selectedRegionsProvider);
  final filters = ref.watch(listFiltersProvider);
  final range = listRange(today, day);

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
                (regions.isEmpty || regions.contains(e.region)) &&
                filters.every((f) => f.matches(e)),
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
