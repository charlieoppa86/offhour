import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/seoul_time.dart';
import '../../../data/calendar_repository.dart';
import '../../../shared/widgets/status_view.dart';
import '../../../theme/offhour_theme.dart';
import '../calendar_providers.dart';
import 'event_list_sliver.dart';
import '../../../l10n/dates.dart';
import '../../../l10n/l10n.dart';

/// SCR-003 캘린더 보기: 월 헤더 + 월간 캘린더 + (빈 상태·에러) 안내.
class CalendarViewSlivers extends StatelessWidget {
  const CalendarViewSlivers({super.key});

  @override
  Widget build(BuildContext context) {
    return const SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: MonthHeader()),
        SliverToBoxAdapter(child: CalendarPager()),
        SliverToBoxAdapter(child: CalendarStatus()),
        SliverPadding(padding: EdgeInsets.only(bottom: 24)),
      ],
    );
  }
}

/// C-05 월 헤더. 표시 중인 달과 "이번 달인지"만 구독합니다.
class MonthHeader extends ConsumerWidget {
  const MonthHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(focusedMonthProvider);
    final isThisMonth = ref.watch(
      todayProvider.select(
        (t) => t.year == month.year && t.month == month.month,
      ),
    );
    final notifier = ref.read(focusedMonthProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
      child: Row(
        children: [
          // 좁은 화면·큰 글자에서는 제목을 줄여서 버튼이 밀려나지 않게 합니다.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                yearMonth(context.l10n, month),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          if (!isThisMonth)
            TextButton(
              onPressed: notifier.goToday,
              child: Text(context.l10n.today),
            ),
          IconButton(
            tooltip: context.l10n.prevMonth,
            onPressed: notifier.previous,
            icon: const Icon(Symbols.chevron_left),
          ),
          IconButton(
            tooltip: context.l10n.nextMonth,
            onPressed: notifier.next,
            icon: const Icon(Symbols.chevron_right),
          ),
        ],
      ),
    );
  }
}

/// 좌우로 넘기는 달력. 페이지 번호 ↔ 달을 서로 맞춥니다.
/// 이 위젯은 표시 달이 바뀔 때 페이지만 옮기고(ref.listen), 다시 그려지지 않습니다.
class CalendarPager extends ConsumerStatefulWidget {
  const CalendarPager({super.key});

  /// 요일 머리 20 + 6주 × 72 (DESIGN 8-3). 달마다 주 수가 달라도 높이를 고정해 화면이 출렁이지 않게 합니다.
  static const double height = 20 + 6 * DayCell.height;

  @override
  ConsumerState<CalendarPager> createState() => _CalendarPagerState();
}

class _CalendarPagerState extends ConsumerState<CalendarPager> {
  /// 이 페이지 번호를 오늘이 있는 달로 둡니다 (앞뒤로 충분히 넘길 수 있게).
  static const _basePage = 1200;
  late final DateTime _baseMonth;
  late final PageController _controller;

  DateTime _monthOf(int page) =>
      DateTime.utc(_baseMonth.year, _baseMonth.month + page - _basePage);

  int _pageOf(DateTime month) =>
      _basePage +
      (month.year - _baseMonth.year) * 12 +
      (month.month - _baseMonth.month);

  @override
  void initState() {
    super.initState();
    _baseMonth = FocusedMonthNotifier.firstOf(ref.read(todayProvider));
    _controller = PageController(
      initialPage: _pageOf(ref.read(focusedMonthProvider)),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 헤더 버튼·"오늘"·홈 탭 다시 누르기로 달이 바뀌면 페이지를 옮깁니다.
    ref.listen(focusedMonthProvider, (_, month) {
      final page = _pageOf(month);
      if (_controller.hasClients && _controller.page?.round() != page) {
        _controller.animateToPage(
          page,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    });

    // 날짜 칸은 칸 크기가 고정이라 글자 크기를 최대 1.3배로 제한합니다 (DESIGN 2-2).
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: SizedBox(
        height: CalendarPager.height,
        child: PageView.builder(
          controller: _controller,
          onPageChanged: (page) =>
              ref.read(focusedMonthProvider.notifier).set(_monthOf(page)),
          itemBuilder: (context, page) => MonthGrid(month: _monthOf(page)),
        ),
      ),
    );
  }
}

/// 한 달 칸. 상태를 구독하지 않고 날짜 칸을 배치만 합니다.
class MonthGrid extends StatelessWidget {
  const MonthGrid({super.key, required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime.utc(month.year, month.month + 1, 0).day;
    final leading = month.weekday % 7; // 일요일 시작: 일=0 … 토=6
    final caption = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: context.colors.text3);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          SizedBox(
            height: 20,
            child: Row(
              children: [
                // 2023-01-01은 일요일: 일~토 요일 이름을 언어에 맞게
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Center(
                      child: Text(
                        weekdayShort(
                          context.l10n,
                          DateTime.utc(2023, 1, 1 + i),
                        ),
                        style: caption,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (var week = 0; week < 6; week++)
            SizedBox(
              height: DayCell.height,
              child: Row(
                children: [
                  for (var wd = 0; wd < 7; wd++)
                    Expanded(
                      child: _cell(week * 7 + wd - leading + 1, daysInMonth),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// 다른 달 날짜는 표시하지 않음 (DESIGN 8-3)
  Widget _cell(int day, int daysInMonth) => day < 1 || day > daysInMonth
      ? const SizedBox.shrink()
      : DayCell(day: DateTime.utc(month.year, month.month, day));
}

/// 날짜 칸 하나. 자기 날의 행사 수, 오늘/지난 날 여부, 시트가 열렸는지만 구독합니다.
/// 날짜 아래에 그날 볼 수 있는 행사(전시+팝업, 필터 반영) 개수를 숫자로 보입니다 (DESIGN 8-3).
class DayCell extends ConsumerWidget {
  const DayCell({super.key, required this.day});

  final DateTime day;

  static const double height = 72;

  /// 개수 줄 높이. 글자가 커져도 칸을 넘지 않게 줄여서 맞춥니다.
  static const double countHeight = 16;

  /// 100곳 이상은 "99+"
  static String countLabel(int n) => n > 99 ? '99+' : '$n';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(dayCountProvider(day));
    final (isToday, isPast) = ref.watch(
      todayProvider.select((t) => (t == day, day.isBefore(t))),
    );
    final isOpened = ref.watch(openedDayProvider.select((d) => d == day));

    final colors = context.colors;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final number = Text(
      '${day.day}',
      style: textTheme.bodyLarge?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: isToday ? FontWeight.w600 : null,
        color: isToday
            ? scheme.onPrimary
            : isPast
            ? colors.text3
            : scheme.onSurface,
      ),
    );

    return Semantics(
      button: true,
      label: context.l10n.calendarDaySemantics(
        monthDay(context.l10n, day),
        count ?? 0,
      ),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        onTap: () => _open(context, ref),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isToday ? scheme.primary : null,
                border: isOpened && !isToday
                    ? Border.all(color: scheme.primary, width: 1.5)
                    : null,
              ),
              child: number,
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: countHeight,
              child: count == null || count == 0
                  ? null
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        countLabel(count),
                        style: textTheme.labelSmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: isPast ? colors.text3 : colors.text2,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final opened = ref.read(openedDayProvider.notifier)..set(day);
    final ymd =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    await context.push('/home/day/$ymd');
    opened.set(null);
  }
}

/// 달력 아래 안내: 그 달 빈 상태 또는 에러 (SCR-003 3절).
class CalendarStatus extends ConsumerWidget {
  const CalendarStatus({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = SeoulTime.monthKey(ref.watch(focusedMonthProvider));
    final hasError = ref.watch(
      filteredMonthEventsProvider(month)
          .select((a) => a.hasError && !a.hasValue),
    );
    final isEmpty = ref.watch(monthIsEmptyProvider(month));

    if (hasError) {
      return StatusView.error(
        onRetry: () => ref.invalidate(calendarMonthProvider(month)),
      );
    }
    if (!isEmpty) return const SizedBox.shrink();
    return const EmptyCategoryView(span: EmptySpan.month);
  }
}
