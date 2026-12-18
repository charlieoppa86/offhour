import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';
import '../../theme/offhour_theme.dart';
import '../notifications/notification_gateways.dart';
import '../notifications/notification_providers.dart';
import '../push/push_providers.dart';
import '../../l10n/l10n.dart';

/// 첫 실행 마무리: 온보딩 완료(LS-01) 저장 → 홈.
void finishOnboarding(WidgetRef ref, BuildContext context) {
  ref.read(sharedPreferencesProvider).setBool(LocalKeys.onboardingDone, true);
  context.go('/home');
}

/// SCR-019 온보딩 알림 허용 (2026-12-14). 지역 선택(SCR-002) 다음, 첫 실행 때만.
///
/// 시스템 권한 창을 띄우기 전에 무엇을 알려 주는지 먼저 설명합니다.
/// 권한을 물을 수 없는 상태(이미 허용·거부)면 SCR-002가 이 화면을 건너뜁니다.
/// 관심 지역 새 행사 알림(LS-16)은 광고성 정보라 따로 체크해야 켜집니다 (기본 해제).
class NotificationOnboardingScreen extends ConsumerStatefulWidget {
  const NotificationOnboardingScreen({super.key});

  @override
  ConsumerState<NotificationOnboardingScreen> createState() =>
      _NotificationOnboardingScreenState();
}

class _NotificationOnboardingScreenState
    extends ConsumerState<NotificationOnboardingScreen> {
  final _regionNews = ValueNotifier(false);
  bool _asking = false;

  @override
  void dispose() {
    _regionNews.dispose();
    super.dispose();
  }

  Future<void> _allow() async {
    if (_asking) return;
    _asking = true;
    final messenger = ScaffoldMessenger.of(context);
    // 여기서 물었으니 첫 찜 때 안내(SCR-018)는 다시 띄우지 않음
    await ref
        .read(sharedPreferencesProvider)
        .setBool(LocalKeys.notifyPromptShown, true);
    ref.read(notifyEnabledProvider.notifier).set(true);
    ref.read(regionNewsEnabledProvider.notifier).set(_regionNews.value);
    final result = await ref
        .read(notificationPermissionProvider.notifier)
        .request();
    if (!mounted) return;
    if (result != NotiPermission.granted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(context.l10n.canTurnOnLater),
            duration: const Duration(seconds: 2),
          ),
        );
    }
    finishOnboarding(ref, context);
  }

  /// 나중에: 아무것도 켜지 않음. 첫 찜 때 한 번 더 안내합니다 (SCR-018).
  void _later() => finishOnboarding(ref, context);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    return PopScope(
      // 안드로이드 뒤로 가기 = 나중에 (앱이 꺼지지 않게)
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _later();
      },
      child: Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Symbols.notifications_active,
                        size: 40,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Semantics(
                        header: true,
                        child: Text(
                          context.l10n.onboardingNotiTitle,
                          style: textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.l10n.onboardingNotiSub,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.text2,
                        ),
                      ),
                      const SizedBox(height: 24),
                      _Reason(
                        icon: Symbols.event_busy,
                        text: context.l10n.reasonEnding,
                      ),
                      _Reason(
                        icon: Symbols.storefront,
                        text: context.l10n.reasonOpening,
                      ),
                      _Reason(
                        icon: Symbols.campaign,
                        text: context.l10n.reasonNews,
                      ),
                      const SizedBox(height: 16),
                      _RegionNewsCheck(value: _regionNews),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: FilledButton(
                  onPressed: _allow,
                  child: Text(context.l10n.getNotifications),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: TextButton(
                  onPressed: _later,
                  child: Text(context.l10n.later),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: context.colors.text2),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}

/// 관심 지역 새 행사 알림 동의 (선택). 체크해도 이 줄만 다시 그립니다.
class _RegionNewsCheck extends StatelessWidget {
  const _RegionNewsCheck({required this.value});

  final ValueNotifier<bool> value;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: value,
      builder: (context, checked, _) => CheckboxListTile.adaptive(
        value: checked,
        onChanged: (v) => value.value = v ?? false,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(context.l10n.regionNewsOptIn),
        subtitle: Text(context.l10n.regionNewsOptInSub),
      ),
    );
  }
}
