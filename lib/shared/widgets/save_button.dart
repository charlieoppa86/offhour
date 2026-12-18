import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics.dart';
import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/event_summary.dart';
import '../../features/notifications/notification_prompt.dart';
import '../../features/notifications/notification_providers.dart';
import '../../features/saves/saves_providers.dart';
import '../../l10n/l10n.dart';

/// CMP-02 찜 하트. 이 위젯만 isSavedProvider(id)를 구독하므로,
/// 찜을 누르면 리스트 아이템 전체가 아니라 **이 하트만** 다시 그려집니다.
class SaveButton extends ConsumerWidget {
  const SaveButton({super.key, required this.event});

  final EventSummary event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(isSavedProvider(event.id));
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: saved ? context.l10n.unsave : context.l10n.save,
      onPressed: () => toggleSaveWithFeedback(context, ref, event),
      icon: Icon(
        Symbols.favorite,
        fill: saved ? 1 : 0,
        color: saved ? scheme.primary : scheme.onSurfaceVariant,
      ),
    );
  }
}

/// 찜 토글 + CMP-07 토스트 (PRD 6절 문구) + 첫 찜이면 알림 허용 안내(SCR-018).
/// 하트(CMP-02)와 상세 화면 찜 바(SCR-014 C-09)가 함께 씁니다.
/// 가장 가까운 ScaffoldMessenger에 띄우므로, 바텀시트 안에서는 시트 위에 보입니다.
void toggleSaveWithFeedback(
  BuildContext context,
  WidgetRef ref,
  EventSummary event,
) {
  final controller = ref.read(savesControllerProvider);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final result = controller.toggle(event);

  void show(String text, {SnackBarAction? action}) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        action: action,
        duration: const Duration(seconds: 2),
      ),
    );

  switch (result) {
    case null:
      show(context.l10n.connectionUnstable);
    case SaveToggle.saved:
      ref.read(analyticsProvider).eventSave(event.id, event.category.name);
      final daysLeft = SeoulTime.daysUntil(
        event.endDate,
        today: ref.read(todayProvider),
      );
      final endsSoon = daysLeft >= 0 && daysLeft <= 3;
      // 내일 이후 시작이면 오픈 전날 알림도 감 (NOTI-02)
      final opensLater =
          SeoulTime.daysUntil(
                event.startDate,
                today: ref.read(todayProvider),
              ) >=
              2 &&
          ref.read(openingNotifyEnabledProvider);
      show(switch (endsSoon) {
        true => context.l10n.savedEndingSoon,
        _ when (ref.read(notificationsActiveProvider) ?? false) && opensLater =>
          context.l10n.savedRemindOpening,
        _ when ref.read(notificationsActiveProvider) ?? false =>
          context.l10n.savedRemindEnding,
        _ => context.l10n.savedToast,
      });
      // SCR-018: 첫 찜이면 알림 허용 안내 (찜 토스트와 함께, 한 번만)
      unawaited(
        maybePromptNotifications(
          context,
          ref,
          messenger: messenger,
          endsWithin3Days: endsSoon,
          opensLater: opensLater,
        ),
      );
    case SaveToggle.removed:
      show(
        context.l10n.unsavedToast,
        action: SnackBarAction(
          label: context.l10n.undo,
          onPressed: () => controller.toggle(event),
        ),
      );
  }
}
