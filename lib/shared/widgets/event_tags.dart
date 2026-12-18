import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../data/event_summary.dart';
import 'dn_badge.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';

/// NEW 배지 (2026-12-18): 시작한 지 [EventSummary.newDays]일 안인 행사.
/// 오늘 날짜만 구독해 하루 한 번만 다시 그려지고, NEW가 아니면 아무것도 그리지 않습니다.
class NewBadge extends ConsumerWidget {
  const NewBadge({super.key, required this.event, this.trailingGap = 6});

  final EventSummary event;

  /// 배지 뒤 간격 (배지가 없으면 간격도 없음)
  final double trailingGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!event.isNewOn(ref.watch(todayProvider))) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(right: trailingGap),
      child: Semantics(
        label: context.l10n.newBadgeSemantics,
        excludeSemantics: true,
        child: Container(
          height: DnBadge.heightFor(MediaQuery.textScalerOf(context)),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: const BorderRadius.all(Radius.circular(4)),
          ),
          child: Text(
            'NEW',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: scheme.onPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// 입장료·입장 방식 짧은 표시 ("무료 · 예약 필수"). 모르면 null.
String? entryTags(AppLocalizations l, EventSummary e) {
  final parts = [?e.admission?.label(l), ?e.entry?.label(l)];
  return parts.isEmpty ? null : parts.join(' · ');
}
