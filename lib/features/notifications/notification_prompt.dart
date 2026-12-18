import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoDialogAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';
import 'notification_gateways.dart';
import 'notification_providers.dart';

/// SCR-018 알림 허용 안내.
///
/// 첫 찜 직후 한 번만(LS-06) 왜 알림이 필요한지 먼저 설명하고, 동의하면 기기 권한을 요청합니다.
/// 이미 알림을 받고 있거나(권한 허용), 사용자가 알림 설정에서 직접 끈 경우에는 띄우지 않습니다.
///
/// [messenger]: 결과 토스트를 띄울 곳 (찜을 누른 화면의 것 — 시트 안이면 시트 위).
/// [endsWithin3Days]: 방금 찜한 행사가 3일 안에 끝나면 허용해도 그 행사 알림은 없으므로 문구를 바꿉니다 (UC-05).
Future<void> maybePromptNotifications(
  BuildContext context,
  WidgetRef ref, {
  required ScaffoldMessengerState? messenger,
  required bool endsWithin3Days,
  bool opensLater = false,
}) async {
  final prefs = ref.read(sharedPreferencesProvider);
  if (prefs.getBool(LocalKeys.notifyPromptShown) ?? false) return;

  final permission = ref.read(notificationPermissionProvider).value;
  final userTurnedOff = !ref.read(notifyEnabledProvider);
  // 다시 뜨지 않게 먼저 저장 (UC-03)
  await prefs.setBool(LocalKeys.notifyPromptShown, true);
  if (permission == NotiPermission.granted || userTurnedOff) return;
  if (!context.mounted) return;

  final accepted = await showAdaptiveDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const NotificationPromptDialog(),
  );

  void toast(String text, {SnackBarAction? action}) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        action: action,
        duration: const Duration(seconds: 2),
      ),
    );

  if (accepted != true) {
    toast('설정에서 언제든 켤 수 있어요');
    return;
  }

  final notifier = ref.read(notificationPermissionProvider.notifier);
  final before =
      permission ?? await ref.read(permissionGatewayProvider).status();
  if (before == NotiPermission.blocked) {
    // 재설치 등으로 이미 거부된 상태: 시스템 창이 뜨지 않으므로 휴대폰 설정으로 안내 (UC-04)
    toast(
      '휴대폰 설정에서 알림을 켜 주세요',
      action: SnackBarAction(
        label: '설정 열기',
        onPressed: () => ref.read(permissionGatewayProvider).openSettings(),
      ),
    );
    return;
  }

  ref.read(notifyEnabledProvider.notifier).set(true);
  final result = await notifier.request();
  if (result == NotiPermission.granted) {
    // 예약은 reminderPlanProvider가 찜 목록 기준으로 알아서 합니다 (NOTI-01)
    toast(
      endsWithin3Days
          ? '찜했어요. 곧 끝나니 서둘러 주세요'
          : opensLater
          ? '열리기 전날 알려드릴게요'
          : '끝나기 3일 전에 알려드릴게요',
    );
  } else {
    toast('설정에서 언제든 켤 수 있어요'); // 찜은 그대로 (UC-02)
  }
}

/// C-01 다이얼로그. 바깥을 눌러도 닫히지 않습니다. "알림 받기" → true, "나중에" → false.
class NotificationPromptDialog extends StatelessWidget {
  const NotificationPromptDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final cupertino = switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => true,
      _ => false,
    };

    Widget action(String label, {required bool value, bool primary = false}) {
      void pop() => Navigator.of(context).pop(value);
      if (cupertino) {
        return CupertinoDialogAction(
          onPressed: pop,
          isDefaultAction: primary,
          child: Text(label),
        );
      }
      return TextButton(
        onPressed: pop,
        style: primary
            ? null
            : TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        child: Text(label),
      );
    }

    return AlertDialog.adaptive(
      icon: const Icon(Symbols.notifications_active, size: 32),
      title: const Text('끝나기 전에 알려드릴까요?'),
      content: const Text(
        '찜한 전시·팝업이 끝나기 3일 전, 아직 시작 전이면 열리기 전날 오전 10시에 알려드려요. 그 밖에는 제보 등록과 공지처럼 꼭 필요한 알림만 보내요',
      ),
      actions: [
        action('나중에', value: false),
        action('알림 받기', value: true, primary: true),
      ],
    );
  }
}
