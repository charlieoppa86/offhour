import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/seoul_time.dart';
import '../../../data/calendar_repository.dart';
import '../../../shared/widgets/event_list_tile.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/status_view.dart';
import '../../../theme/offhour_theme.dart';
import '../calendar_providers.dart';
import '../home_providers.dart';
import '../../../l10n/dates.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/labels.dart';

/// SCR-004 날짜별 행사 목록 (바텀시트, 처음 60% · 최대 90%, 끌어내리면 닫힘).
/// 홈이 받아 둔 월 묶음으로 계산하므로 서버를 다시 부르지 않습니다.
class DaySheet extends StatelessWidget {
  const DaySheet({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      snap: true,
      snapSizes: const [0.6],
      // 시트 안 토스트(찜·되돌리기)가 시트 뒤에 가려지지 않도록 시트만의 Scaffold를 둡니다.
      builder: (context, controller) => ScaffoldMessenger(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: CustomScrollView(
            controller: controller,
            slivers: [
              SliverToBoxAdapter(child: DaySheetHeader(day: day)),
              DaySheetList(day: day),
              const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
            ],
          ),
        ),
      ),
    );
  }
}

/// C-02 "12월 14일 (일) · 12곳" + 적용 중 필터 요약("팝업 · 성수, 용산").
/// 그날 개수와 필터만 구독합니다.
class DaySheetHeader extends ConsumerWidget {
  const DaySheetHeader({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPast = ref.watch(todayProvider.select((t) => day.isBefore(t)));
    final count = isPast
        ? null
        : ref.watch(dayEventsProvider(day).select((a) => a.value?.length));
    final category = ref.watch(categoryFilterProvider);
    final regions = ref.watch(selectedRegionsProvider);
    final genre = ref.watch(genreFilterProvider);

    final l10n = context.l10n;
    final filters = [
      category.label(l10n),
      if (genre != null) genreName(l10n, category.category, genre),
      if (regions.isNotEmpty) regionsSummary(l10n, regions),
    ];
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              [
                monthDayWeekday(l10n, day),
                if (count != null) l10n.countPlaces(count),
              ].join(' · '),
              style: textTheme.titleLarge?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (filters.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              filters.join(' · '),
              style: textTheme.bodyMedium?.copyWith(
                color: context.colors.text2,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// C-03 행사 목록. 그날 결과(IList)만 구독합니다.
class DaySheetList extends ConsumerWidget {
  const DaySheetList({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPast = ref.watch(todayProvider.select((t) => day.isBefore(t)));
    if (isPast) {
      return SliverToBoxAdapter(
        child: StatusView(title: context.l10n.pastDate),
      );
    }

    final events = ref.watch(dayEventsProvider(day));
    return switch (events) {
      AsyncData(:final value) when value.isEmpty => SliverToBoxAdapter(
        child: StatusView(
          title: context.l10n.daySheetEmpty(
            ref.watch(categoryFilterProvider).category.name,
          ),
        ),
      ),
      AsyncData(:final value) => SliverFixedExtentList(
        itemExtent: EventListTile.extentOf(context),
        delegate: SliverChildBuilderDelegate(
          (context, i) =>
              EventListTile(key: ValueKey(value[i].id), event: value[i]),
          childCount: value.length,
          findChildIndexCallback: (key) {
            final id = (key as ValueKey<String>).value;
            final i = value.indexWhere((e) => e.id == id);
            return i < 0 ? null : i;
          },
        ),
      ),
      // 홈 데이터가 아직 없어도 날짜 탭은 막지 않고, 시트에서 다시 시도 (SCR-004 3절)
      AsyncError() => SliverToBoxAdapter(
        child: StatusView.error(
          onRetry: () =>
              ref.invalidate(calendarMonthProvider(SeoulTime.monthKey(day))),
        ),
      ),
      _ => const EventListSkeletonSliver(count: 3),
    };
  }
}
