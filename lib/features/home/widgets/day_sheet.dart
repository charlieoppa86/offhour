import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/seoul_time.dart';
import '../../../data/calendar_repository.dart';
import '../../../data/regions.dart';
import '../../../shared/widgets/event_list_tile.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/status_view.dart';
import '../../../theme/offhour_theme.dart';
import '../calendar_providers.dart';
import '../home_providers.dart';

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

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPast = ref.watch(todayProvider.select((t) => day.isBefore(t)));
    final count = isPast
        ? null
        : ref.watch(dayEventsProvider(day).select((a) => a.value?.length));
    final category = ref.watch(categoryFilterProvider);
    final regions = ref.watch(selectedRegionsProvider);

    final filters = [
      if (category != CategoryFilter.all) category.label,
      if (regions.isNotEmpty) Regions.summary(regions),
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
              '${day.month}월 ${day.day}일 (${_weekdays[day.weekday - 1]})'
              '${count == null ? '' : ' · $count곳'}',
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
      return const SliverToBoxAdapter(
        child: StatusView(title: '지난 날짜예요. 오늘 이후 날짜를 골라 주세요'),
      );
    }

    final events = ref.watch(dayEventsProvider(day));
    return switch (events) {
      AsyncData(:final value) when value.isEmpty => SliverToBoxAdapter(
        child: StatusView(title: emptyText(ref.watch(categoryFilterProvider))),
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

  /// "이 날은 열린 {종류}가 없어요" — 받침에 따라 이/가.
  static String emptyText(CategoryFilter c) => switch (c) {
    CategoryFilter.all => '이 날은 열린 행사가 없어요',
    CategoryFilter.exhibition => '이 날은 열린 전시가 없어요',
    CategoryFilter.popup => '이 날은 열린 팝업이 없어요',
  };
}
