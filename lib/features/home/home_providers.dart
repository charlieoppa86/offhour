import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/calendar_repository.dart';
import '../../data/event_genres.dart';
import '../../data/event_summary.dart';

// ── 홈 화면 설정값 ───────────────────────────────────────────────
// 값마다 provider를 따로 둡니다. 날짜 띠는 고른 날만, 정렬은 정렬만 구독하므로
// 하나를 바꿔도 다른 칸·버튼은 다시 그려지지 않습니다.

enum HomeView { calendar, list }

/// 종류 탭 (C-03). 팝업이 앱의 중심이라 팝업이 먼저, "전체"는 없음 (찜한 곳이 모두 함께 보여 줌).
/// 화면 이름은 l10n/labels.dart (다국어).
enum CategoryFilter {
  popup,
  exhibition,
  fair;

  /// 이 탭이 보여 주는 행사 종류
  EventCategory get category => switch (this) {
    CategoryFilter.popup => EventCategory.popup,
    CategoryFilter.exhibition => EventCategory.exhibition,
    CategoryFilter.fair => EventCategory.fair,
  };

  bool matches(EventCategory c) => c == category;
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

enum ListSort { ending, newest }

/// 리스트 보기 조건 (2026-12-18). 입장료·입장 방식을 모르는 행사는 조건을 켜면 빠집니다.
enum ListFilter {
  free,
  walkIn;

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

/// 관심 분류 칩 (2026-12-26). null = 전체. 하나만 고릅니다.
/// 종류 탭을 바꾸면 전체로 돌아갑니다 (종류마다 칩이 다름). 저장하지 않습니다.
final genreFilterProvider = NotifierProvider<GenreFilterNotifier, String?>(
  GenreFilterNotifier.new,
);

class GenreFilterNotifier extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(categoryFilterProvider);
    return null;
  }

  void set(String? genre) => state = genre;
}

/// 고른 관심 분류에 들어가는 행사인지 (전체면 모두)
bool matchesGenre(String? genre, EventSummary e) =>
    genre == null || e.genres.contains(genre);

/// 칩으로 보여 줄 최소 행사 수: 이보다 적은 분류는 칩을 숨김 (눌러도 한두 개뿐인 칩이 줄지어 보이지 않게)
const genreChipMinEvents = 3;

/// 종류별 관심 분류 행사 수 (지역 기준, 이번 달·다음 달에 아직 안 끝난 행사). 한 행사가 여러 분류에 셀 수 있음.
/// 날짜를 바꿀 때마다 칩이 나타났다 사라지지 않게 날짜와는 상관없이 셉니다. 카테고리 탭도 이 수를 씁니다.
final genreCountsProvider = Provider.family<IMap<String, int>, EventCategory>((
  ref,
  category,
) {
  final today = ref.watch(todayProvider);
  final regions = ref.watch(selectedRegionsProvider);
  final months = {
    SeoulTime.monthKey(today),
    SeoulTime.monthKey(DateTime.utc(today.year, today.month + 1)),
  };
  final counts = <String, int>{};
  final seen = <String>{};
  for (final m in months) {
    for (final e
        in ref.watch(calendarMonthProvider(m)).value ??
            const <EventSummary>[]) {
      if (!seen.add(e.id) ||
          e.endDate.isBefore(today) ||
          e.category != category ||
          (regions.isNotEmpty && !regions.contains(e.region))) {
        continue;
      }
      for (final g in e.genres) {
        counts[g] = (counts[g] ?? 0) + 1;
      }
    }
  }
  return counts.lock;
});

/// 관심 분류 칩에 보일 분류: 지금 종류 탭에서 행사가 [genreChipMinEvents] 이상인 분류 (정의 순서). 고른 분류는 적어도 남겨 둡니다.
final visibleGenresProvider = Provider<IList<String>>((ref) {
  final category = ref.watch(categoryFilterProvider).category;
  final counts = ref.watch(genreCountsProvider(category));
  final selected = ref.watch(genreFilterProvider);
  return [
    for (final g in EventGenres.of(category))
      if ((counts[g] ?? 0) >= genreChipMinEvents || g == selected) g,
  ].lock;
});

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
  final genre = ref.watch(genreFilterProvider);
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
                matchesGenre(genre, e) &&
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
