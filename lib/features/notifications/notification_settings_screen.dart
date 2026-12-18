import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/offhour_theme.dart';
import '../home/home_providers.dart';
import '../push/push_providers.dart';
import 'notification_gateways.dart';
import 'notification_providers.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';

/// SCR-008 알림 설정. 화면은 배치만 하고, 배너·토글이 각자 필요한 값만 구독합니다.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.notifications)),
      body: ListView(
        children: const [
          PermissionBanner(),
          EndingReminderSwitch(),
          OpeningReminderSwitch(),
          RegionNewsSwitch(),
        ],
      ),
    );
  }
}

/// C-02 권한 안내 배너. 휴대폰 설정에서 알림이 꺼져 있을 때만 보입니다.
/// 설정 앱에서 돌아오면 권한을 다시 확인해 저절로 사라집니다.
class PermissionBanner extends ConsumerWidget {
  const PermissionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(
      notificationPermissionProvider.select(
        (p) => p.value == NotiPermission.blocked,
      ),
    );
    if (!blocked) return const SizedBox.shrink();

    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Symbols.notifications_off, color: colors.text2),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.l10n.phoneNotificationsOff,
                      style: textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () =>
                      ref.read(permissionGatewayProvider).openSettings(),
                  child: Text(context.l10n.openPhoneSettings),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// C-03 "끝나기 3일 전 알림" 토글.
/// 켜져 보이는 건 LS-05와 기기 권한이 모두 켜졌을 때. 기기 권한이 거부돼 있으면 회색.
class EndingReminderSwitch extends ConsumerWidget {
  const EndingReminderSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(notifyEnabledProvider);
    final permission = ref.watch(notificationPermissionProvider).value;
    final usable = permission != null && permission != NotiPermission.blocked;

    return SwitchListTile.adaptive(
      title: Text(context.l10n.endingReminderTitle),
      subtitle: Text(context.l10n.endingReminderSubtitle),
      value: enabled && permission == NotiPermission.granted,
      onChanged: usable ? (on) => _change(context, ref, on) : null,
    );
  }

  Future<void> _change(BuildContext context, WidgetRef ref, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final turnedOnText = context.l10n.notificationsTurnedOn;
    void toast(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );

    if (!on) {
      ref.read(notifyEnabledProvider.notifier).set(false); // → 예약 전부 취소
      toast(context.l10n.notificationsTurnedOff);
      return;
    }
    // 켜기: 저장값을 먼저 켜 두면, 나중에 휴대폰 설정에서 허용하고 돌아와도 바로 켜집니다 (UC-03).
    ref.read(notifyEnabledProvider.notifier).set(true);
    final result = await ref
        .read(notificationPermissionProvider.notifier)
        .request();
    if (result == NotiPermission.granted) toast(turnedOnText); // → 찜 목록 기준 재예약
  }
}

/// "오픈 전날 알림" 토글 (NOTI-02, LS-19). 찜 알림(C-03)이 켜져 있을 때만 바꿀 수 있습니다.
class OpeningReminderSwitch extends ConsumerWidget {
  const OpeningReminderSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opening = ref.watch(openingNotifyEnabledProvider);
    final active = ref.watch(notificationsActiveProvider) ?? false;

    return SwitchListTile.adaptive(
      title: Text(context.l10n.openingReminderTitle),
      subtitle: Text(context.l10n.openingReminderSubtitle),
      value: opening && active,
      onChanged: active
          ? (on) {
              ref.read(openingNotifyEnabledProvider.notifier).set(on);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(
                      on
                          ? context.l10n.openingReminderOn
                          : context.l10n.openingReminderOff,
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );
            }
          : null,
    );
  }
}

/// 관심 지역 새 행사 알림 (PUSH-03, LS-16). 광고성 정보가 될 수 있어 사용자가 켤 때만 받습니다.
/// 켜면 관심 지역 토픽을 구독하고(OffhourApp이 pushTopicsProvider로 처리), 끄면 해지합니다.
class RegionNewsSwitch extends ConsumerWidget {
  const RegionNewsSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(regionNewsEnabledProvider);
    final permission = ref.watch(notificationPermissionProvider).value;
    final usable = permission != null && permission != NotiPermission.blocked;
    final regions = regionsSummary(
      context.l10n,
      ref.watch(selectedRegionsProvider),
    );

    return SwitchListTile.adaptive(
      title: Text(context.l10n.regionNewsTitle),
      subtitle: Text(context.l10n.regionNewsSubtitle(regions)),
      value: enabled && permission == NotiPermission.granted,
      onChanged: usable ? (on) => _change(context, ref, on) : null,
    );
  }

  Future<void> _change(BuildContext context, WidgetRef ref, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    void toast(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );

    final turnedOn = context.l10n.regionNewsOn;
    ref.read(regionNewsEnabledProvider.notifier).set(on);
    if (!on) {
      toast(context.l10n.regionNewsOff);
      return;
    }
    final result = await ref
        .read(notificationPermissionProvider.notifier)
        .request();
    if (result == NotiPermission.granted) toast(turnedOn);
  }
}
