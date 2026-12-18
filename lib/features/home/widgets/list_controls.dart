import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../theme/offhour_theme.dart';
import '../calendar_providers.dart';
import '../home_providers.dart';

/// 리스트 보기 목록 위: 제목 문장 · 정렬. 날짜 띠는 위에 고정된 HomeStickyHeader에 있습니다.
/// 줄 자체는 상태가 없습니다.
class ListControls extends StatelessWidget {
  const ListControls({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 12, 4),
      child: Row(
        children: [
          Expanded(child: ListHeading()),
          SizedBox(width: 8),
          ListSortButton(),
        ],
      ),
    );
  }
}

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// C-11 날짜 띠: [주말] [오늘] [내일] … 2주. "언제 갈지"를 날짜로 바로 고릅니다.
/// 칸마다 그날 열려 있는 곳 수를 보여 줘서 고르기 전에 결과를 알 수 있습니다.
/// 이 위젯은 날짜 목록(자정에만 바뀜)만 구독하고, 칸이 각자 자기 숫자·선택 여부만 구독합니다.
class DateStrip extends ConsumerWidget {
  const DateStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(listStripDaysProvider);
    return SizedBox(
      height: _StripCell.height(context),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: days.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) => i == 0
            ? const WeekendCell()
            : DayStripCell(
                key: ValueKey(days[i - 1]),
                day: days[i - 1],
                isToday: i == 1,
              ),
      ),
    );
  }
}

/// "주말" 칸. 이번 주말 행사 수와 선택 여부만 구독합니다.
class WeekendCell extends ConsumerWidget {
  const WeekendCell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(listDayProvider.select((d) => d.isWeekend));
    final count = ref.watch(weekendCountProvider);
    return _StripCell(
      top: '주말',
      main: '토·일',
      count: count,
      selected: selected,
      semantics: '이번 주말${count == null ? '' : ', $count곳'}',
      onTap: () =>
          ref.read(listDayProvider.notifier).set(const ListDay.weekend()),
    );
  }
}

/// 날짜 칸. 그날 행사 수(dayCountProvider)와 선택 여부만 구독합니다.
class DayStripCell extends ConsumerWidget {
  const DayStripCell({super.key, required this.day, required this.isToday});

  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(listDayProvider.select((d) => d.date == day));
    final count = ref.watch(dayCountProvider(day));
    final weekday = _weekdays[day.weekday - 1];
    return _StripCell(
      top: isToday ? '오늘' : weekday,
      main: '${day.day}',
      count: count,
      selected: selected,
      semantics:
          '${isToday ? '오늘 ' : ''}${day.month}월 ${day.day}일 $weekday요일'
          '${count == null ? '' : ', $count곳'}',
      onTap: () => ref.read(listDayProvider.notifier).set(ListDay.on(day)),
    );
  }
}

/// 날짜 띠 칸 모양: 위 작은 글자(오늘·요일·주말) / 가운데 날짜 / 아래 행사 수. 고르면 라임 배경.
class _StripCell extends StatelessWidget {
  const _StripCell({
    required this.top,
    required this.main,
    required this.count,
    required this.selected,
    required this.semantics,
    required this.onTap,
  });

  final String top;
  final String main;
  final int? count;
  final bool selected;
  final String semantics;
  final VoidCallback onTap;

  /// 글자 크기를 키워도 잘리지 않게 높이를 글자 배율에 맞춥니다.
  static double height(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(64) + 8;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    final sub = selected ? scheme.onPrimary : colors.text3;
    return Semantics(
      button: true,
      selected: selected,
      label: semantics,
      excludeSemantics: true,
      child: Material(
        color: selected ? scheme.primary : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: selected
              ? BorderSide.none
              : BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (selected) return;
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SizedBox(
            width: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(top, style: text.labelSmall?.copyWith(color: sub)),
                Text(
                  main,
                  maxLines: 1,
                  style: text.titleMedium?.copyWith(
                    color: fg,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  count == null ? ' ' : '$count곳',
                  style: text.labelSmall?.copyWith(color: sub),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 목록 제목: "오늘(12월 16일) 열려 있는 팝업 8곳", "이번 주말(12.19~20) 열려 있는 전시 3곳".
/// 고른 날·종류·결과 **개수만** 구독하므로 정렬만 바뀌면 다시 그려지지 않습니다.
class ListHeading extends ConsumerWidget {
  const ListHeading({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(listDayProvider);
    final today = ref.watch(todayProvider);
    final category = ref.watch(categoryFilterProvider);
    final count = ref.watch(
      listViewEventsProvider.select((a) => a.value?.length),
    );
    return Semantics(
      header: true,
      child: Text(
        '${headingWhen(day, today)} 열려 있는 ${category.label}'
        '${count == null ? '' : ' $count곳'}',
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }

  /// 고른 날을 문장 앞부분으로
  static String headingWhen(ListDay day, DateTime today) {
    if (day.isWeekend) {
      final r = weekendRange(today);
      final to = r.to.month == r.from.month
          ? '${r.to.day}'
          : '${r.to.month}.${r.to.day}';
      return r.from == r.to
          ? '이번 주말(${r.from.month}.${r.from.day})'
          : '이번 주말(${r.from.month}.${r.from.day}~$to)';
    }
    final d = day.date!;
    final date = '${d.month}월 ${d.day}일';
    return d == today ? '오늘($date)' : '$date(${_weekdays[d.weekday - 1]})';
  }
}

/// C-12 정렬 · 조건(무료만·예약 없이). 정렬과 켠 조건만 구독합니다.
class ListSortButton extends ConsumerWidget {
  const ListSortButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(listSortProvider);
    final filters = ref.watch(listFiltersProvider);
    final label = [
      sort.label,
      for (final f in ListFilter.values)
        if (filters.contains(f)) f.label,
    ].join(' · ');
    return MenuAnchor(
      menuChildren: [
        for (final s in ListSort.values)
          MenuItemButton(
            onPressed: () => ref.read(listSortProvider.notifier).set(s),
            trailingIcon: s == sort
                ? const Icon(Symbols.check, size: 18)
                : null,
            child: Text(s.label),
          ),
        const Divider(height: 1),
        for (final f in ListFilter.values)
          CheckboxMenuButton(
            value: filters.contains(f),
            closeOnActivate: false,
            onChanged: (_) => ref.read(listFiltersProvider.notifier).toggle(f),
            child: Text(f.label),
          ),
      ],
      builder: (context, controller, _) => TextButton(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        child: Text('$label ▾', maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
