import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../l10n/dates.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/labels.dart';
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
          Expanded(flex: 3, child: ListHeading()),
          SizedBox(width: 8),
          // 정렬·조건 이름이 긴 언어에서도 제목을 밀어내지 않게 (다국어, 2026-12-18)
          Flexible(flex: 2, child: ListSortButton()),
        ],
      ),
    );
  }
}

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
    final l10n = context.l10n;
    return _StripCell(
      top: l10n.weekendTop,
      main: l10n.weekendMain,
      count: count,
      selected: selected,
      semantics: [
        l10n.thisWeekend,
        if (count != null) l10n.countPlaces(count),
      ].join(', '),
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
    final l10n = context.l10n;
    return _StripCell(
      top: isToday ? l10n.today : weekdayShort(l10n, day),
      main: '${day.day}',
      count: count,
      selected: selected,
      semantics: [
        [
          if (isToday) l10n.today,
          monthDay(l10n, day),
          weekdayLong(l10n, day),
        ].join(' '),
        if (count != null) l10n.countPlaces(count),
      ].join(', '),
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
                _Fit(Text(top, style: text.labelSmall?.copyWith(color: sub))),
                _Fit(
                  Text(
                    main,
                    maxLines: 1,
                    style: text.titleMedium?.copyWith(
                      color: fg,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                _Fit(
                  Text(
                    count == null ? ' ' : context.l10n.countPlaces(count!),
                    style: text.labelSmall?.copyWith(color: sub),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 날짜 칸 글자: 칸 폭(56)을 넘으면 줄여서 한 줄로 ("Weekend", "Sat–Sun" 등 긴 언어)
class _Fit extends StatelessWidget {
  const _Fit(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: FittedBox(fit: BoxFit.scaleDown, child: child),
  );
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
    final l10n = context.l10n;
    final when = headingWhen(l10n, day, today);
    final name = category.label(l10n);
    return Semantics(
      header: true,
      child: Text(
        count == null
            ? l10n.listHeadingNoCount(when, name)
            : l10n.listHeading(when, name, count),
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }

  /// 고른 날을 문장 앞부분으로: "오늘(12월 16일)", "이번 주말(12.19~20)", "12월 17일(목)"
  static String headingWhen(
    AppLocalizations l10n,
    ListDay day,
    DateTime today,
  ) {
    if (day.isWeekend) {
      final r = weekendRange(today);
      final to = r.to.month == r.from.month ? '${r.to.day}' : shortMd(r.to);
      return l10n.headingWeekend(
        r.from == r.to ? shortMd(r.from) : '${shortMd(r.from)}~$to',
      );
    }
    final d = day.date!;
    return d == today
        ? l10n.headingToday(monthDay(l10n, d))
        : l10n.headingDate(monthDay(l10n, d), weekdayShort(l10n, d));
  }
}

/// C-12 정렬 · 조건(무료만·예약 없이). 정렬과 켠 조건만 구독합니다.
class ListSortButton extends ConsumerWidget {
  const ListSortButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(listSortProvider);
    final filters = ref.watch(listFiltersProvider);
    final l10n = context.l10n;
    final label = [
      sort.label(l10n),
      for (final f in ListFilter.values)
        if (filters.contains(f)) f.label(l10n),
    ].join(' · ');
    return MenuAnchor(
      menuChildren: [
        for (final s in ListSort.values)
          MenuItemButton(
            onPressed: () => ref.read(listSortProvider.notifier).set(s),
            trailingIcon: s == sort
                ? const Icon(Symbols.check, size: 18)
                : null,
            child: Text(s.label(l10n)),
          ),
        const Divider(height: 1),
        for (final f in ListFilter.values)
          CheckboxMenuButton(
            value: filters.contains(f),
            closeOnActivate: false,
            onChanged: (_) => ref.read(listFiltersProvider.notifier).toggle(f),
            child: Text(f.label(l10n)),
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
