import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../theme/offhour_theme.dart';
import '../feedback/feedback_sheet.dart';
import '../home/home_providers.dart';
import '../notifications/notification_providers.dart';
import '../push/push_providers.dart';
import '../../core/app_language.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';
import 'language_sheet.dart';

/// 앱 버전 (SCR-007 C-06). 한 번만 읽습니다.
final appVersionProvider = FutureProvider<String>(
  (ref) async => (await PackageInfo.fromPlatform()).version,
);

/// SCR-007 설정. 화면은 배치만 하고, 바뀌는 값은 각 줄이 따로 구독합니다.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.tabSettings)),
      body: ListView(
        children: const [
          LanguageTile(),
          _NotificationTile(),
          _InboxTile(),
          InterestRegionTile(),
          _SubmitTile(),
          _FeedbackTile(),
          _AboutTile(),
        ],
      ),
    );
  }
}

/// 언어 (2026-12-18): 지금 언어 이름(그 언어로) 또는 "기기 설정 따르기". 누르면 언어 선택 시트.
class LanguageTile extends ConsumerWidget {
  const LanguageTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(languagePreferenceProvider);
    return ListTile(
      leading: const Icon(Symbols.language),
      title: Text(languageItemTitle(context.l10n)),
      trailing: _Trailing(
        text: chosen?.nativeName ?? context.l10n.languageSystem,
      ),
      onTap: () => showLanguageSheet(context),
    );
  }
}

/// 오른쪽 상태 글자 (text2) + 화살표
class _Trailing extends StatelessWidget {
  const _Trailing({this.text});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (text != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              text!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colors.text2),
            ),
          ),
        const SizedBox(width: 4),
        Icon(Symbols.chevron_right, color: colors.text3),
      ],
    );
  }
}

/// C-02 알림 + "켜짐/꺼짐" (LS-05와 기기 권한이 모두 켜져야 켜짐, UC-02).
/// 권한 확인 전이거나 실패하면 상태 글자를 비워 둡니다 (3절 에러 상태).
class _NotificationTile extends ConsumerWidget {
  const _NotificationTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(notificationsActiveProvider);
    return ListTile(
      title: Text(context.l10n.notifications),
      trailing: _Trailing(
        text: switch (active) {
          true => context.l10n.on,
          false => context.l10n.off,
          null => null,
        },
      ),
      onTap: () => context.go('/settings/notifications'),
    );
  }
}

/// 받은 알림 + 안 읽은 수. 개수만 구독합니다.
class _InboxTile extends ConsumerWidget {
  const _InboxTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(pushUnreadCountProvider);
    return ListTile(
      title: Text(context.l10n.inbox),
      trailing: _Trailing(
        text: unread == 0 ? null : context.l10n.newNotifications(unread),
      ),
      onTap: () => context.go('/settings/inbox'),
    );
  }
}

/// C-03 관심 지역. 홈 지역 필터와 같은 저장값(LS-02)을 구독하고,
/// 누르면 같은 지역 선택 시트(SCR-017)를 엽니다.
class InterestRegionTile extends ConsumerWidget {
  const InterestRegionTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = regionsSummary(
      context.l10n,
      ref.watch(selectedRegionsProvider),
    );
    return ListTile(
      title: Text(context.l10n.interestRegions),
      trailing: _Trailing(text: summary),
      onTap: () => context.push('/region-select'),
    );
  }
}

/// C-04 행사 제보 (SCR-016)
class _SubmitTile extends StatelessWidget {
  const _SubmitTile();

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(context.l10n.submitEvent),
      trailing: const _Trailing(),
      onTap: () => context.push('/submit'),
    );
  }
}

/// 피드백 보내기: 모달에서 글을 써서 보내면 관리자 웹 피드백 화면(ADM-08)에서 봅니다
class _FeedbackTile extends StatelessWidget {
  const _FeedbackTile();

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(context.l10n.sendFeedback),
      trailing: const _Trailing(),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final sent = context.l10n.feedbackSent;
        if (await showFeedbackSheet(context)) {
          messenger.showSnackBar(SnackBar(content: Text(sent)));
        }
      },
    );
  }
}

/// C-06 앱 정보 + 버전 (SCR-010)
class _AboutTile extends ConsumerWidget {
  const _AboutTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    return ListTile(
      title: Text(context.l10n.aboutApp),
      trailing: _Trailing(text: version == null ? null : 'v$version'),
      onTap: () => context.go('/settings/about'),
    );
  }
}
