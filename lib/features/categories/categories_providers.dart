import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/calendar_repository.dart';
import '../../data/event_summary.dart';
import '../home/home_providers.dart';

/// 분류 목록 화면이 보여 줄 종류·분류 (경로 /categories/:category/:genre)
typedef GenreKey = ({EventCategory category, String genre});

/// 분류 목록: 지금 열려 있는 곳(끝나는 날 가까운 순, 상설 전시는 맨 아래) + 곧 열리는 곳(시작일 순).
@immutable
class GenreEvents {
  const GenreEvents({required this.open, required this.upcoming});
  final IList<EventSummary> open;
  final IList<EventSummary> upcoming;
  int get count => open.length + upcoming.length;

  @override
  bool operator ==(Object other) =>
      other is GenreEvents && other.open == open && other.upcoming == upcoming;

  @override
  int get hashCode => Object.hash(open, upcoming);
}

/// 카테고리 탭 → 분류 목록 (2026-12-26). 범위는 [genreCountsProvider]와 같음:
/// 관심 지역, 이번 달·다음 달 월 묶음에서 아직 안 끝난 행사 → 칸에 적힌 수와 목록 수가 같습니다.
final genreEventsProvider = Provider.family<AsyncValue<GenreEvents>, GenreKey>((
  ref,
  key,
) {
  final today = ref.watch(todayProvider);
  final regions = ref.watch(selectedRegionsProvider);
  final bundles = [
    for (final m in {
      SeoulTime.monthKey(today),
      SeoulTime.monthKey(DateTime.utc(today.year, today.month + 1)),
    })
      ref.watch(calendarMonthProvider(m)),
  ];
  final error = bundles.where((b) => b.hasError && !b.hasValue).firstOrNull;
  if (error != null) return AsyncError(error.error!, error.stackTrace!);
  if (bundles.any((b) => !b.hasValue)) return const AsyncLoading();

  final byId = <String, EventSummary>{
    for (final b in bundles)
      for (final e in b.requireValue)
        if (e.category == key.category &&
            e.genres.contains(key.genre) &&
            !e.endDate.isBefore(today) &&
            (regions.isEmpty || regions.contains(e.region)))
          e.id: e,
  };
  final open = byId.values.where((e) => !e.startDate.isAfter(today)).toList()
    ..sort((a, b) {
      final p = EventSummary.permanentLast(a, b);
      if (p != 0) return p;
      final c = a.endDate.compareTo(b.endDate);
      return c != 0 ? c : a.title.compareTo(b.title);
    });
  final upcoming = byId.values.where((e) => e.startDate.isAfter(today)).toList()
    ..sort((a, b) {
      final c = a.startDate.compareTo(b.startDate);
      return c != 0 ? c : a.title.compareTo(b.title);
    });
  return AsyncData(GenreEvents(open: open.lock, upcoming: upcoming.lock));
});
