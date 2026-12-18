import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../theme/offhour_theme.dart';
import '../../l10n/l10n.dart';

/// CMP-03 D-n 배지 (DESIGN.md 8-5). 오늘 날짜만 구독하므로 하루 한 번만 다시 그려집니다.
class DnBadge extends ConsumerWidget {
  /// 배지 높이: 기본 22, 글자가 커지면 labelMedium 한 줄(16) + 위아래 3만큼 늘어남.
  static double heightFor(TextScaler s) {
    final h = s.scale(12) * 16 / 12 + 6;
    return h > 22 ? h : 22;
  }

  const DnBadge({super.key, required this.startDate, required this.endDate});

  final DateTime startDate;
  final DateTime endDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final colors = context.colors;
    final l10n = context.l10n;
    final daysToStart = SeoulTime.daysUntil(startDate, today: today);
    final daysToEnd = SeoulTime.daysUntil(endDate, today: today);

    final (String text, bool filled, Color? bg) = switch ((
      daysToStart,
      daysToEnd,
    )) {
      (_, < 0) => (l10n.badgeEnded, true, colors.surface2),
      (> 0, _) => (l10n.badgeStartsIn(daysToStart), false, null),
      (_, 0) => (l10n.badgeEndsToday, true, colors.urgent),
      (_, <= 7) => ('D-$daysToEnd', true, colors.urgent),
      _ => ('D-$daysToEnd', false, null),
    };
    final ended = daysToEnd < 0;

    return Container(
      height: heightFor(MediaQuery.textScalerOf(context)),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? bg : null,
        border: filled ? null : Border.all(color: colors.borderStrong),
        borderRadius: const BorderRadius.all(Radius.circular(4)),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: ended
              ? colors.text3
              : filled
              ? colors.onUrgent
              : colors.text2,
        ),
      ),
    );
  }
}
