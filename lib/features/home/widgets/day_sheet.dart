import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/seoul_time.dart';
import '../../../data/calendar_repository.dart';
import '../../../data/regions.dart';
import '../../../shared/widgets/event_list_tile.dart';
import '../../../theme/offhour_theme.dart';
import '../calendar_providers.dart';
import '../home_providers.dart';

/// SCR-004 날짜별 행사 목록 (바텀시트, 처음 60% · 최대 90%).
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
      builder: (context, controller) => CustomScrollView(
        controller: controller,
        slivers: [
          SliverToBoxAdapter(child: DaySheetHeader(day: day)),
          DaySheetList(day: day),
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
    );
  }
}

/// C-02 "12월 14일 (일) · 12곳 · 팝업 · 성수". 개수·필터 요약만 구독합니다.
class DaySheetHeader extends ConsumerWidget {
  const DaySheetHeader({super.key, required this.day});

  final DateTime day;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      dayEventsProvider(day).select((a) => a.value?.length),
    );
    final category = ref.watch(categoryFilterProvider);
    final regions = ref.watch(selectedRegionsProvider);

    final filters = [
      if (category != CategoryFilter.all) category.label,
      if (regions.isNotEmpty)
        regions.length == 1
            ? Regions.name(regions.first)
            : '${Regions.name(regions.first)} 외 ${regions.length - 1}곳',
    ];
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${day.month}월 ${day.day}일 (${_weekdays[day.weekday - 1]})'
            '${count == null ? '' : ' · $count곳'}',
            style: textTheme.titleLarge,
          ),
          if (filters.isNotEmpty)
            Text(
              filters.join(' · '),
              style: textTheme.bodyMedium?.copyWith(
                color: context.colors.text2,
              ),
            ),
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
      return const _SheetMessage('지난 날짜예요. 오늘 이후 날짜를 골라 주세요');
    }

    final events = ref.watch(dayEventsProvider(day));
    return switch (events) {
      AsyncData(:final value) when value.isEmpty => _SheetMessage(
        '이 날은 열린 ${_kind(ref.watch(categoryFilterProvider))}가 없어요',
      ),
      AsyncData(:final value) => SliverFixedExtentList(
        itemExtent: EventListTile.extent,
        delegate: SliverChildBuilderDelegate(
          (context, i) =>
              EventListTile(key: ValueKey(value[i].id), event: value[i]),
          childCount: value.length,
        ),
      ),
      AsyncError() => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Text('인터넷 연결을 확인해 주세요'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.invalidate(
                  calendarMonthProvider(SeoulTime.monthKey(day)),
                ),
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
      ),
      _ => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
    };
  }

  static String _kind(CategoryFilter c) => switch (c) {
    CategoryFilter.all => '행사',
    CategoryFilter.exhibition => '전시',
    CategoryFilter.popup => '팝업',
  };
}

class _SheetMessage extends StatelessWidget {
  const _SheetMessage(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
        child: Center(
          child: Text(text, style: TextStyle(color: context.colors.text2)),
        ),
      ),
    );
  }
}
