import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/regions.dart';
import '../../theme/offhour_theme.dart';
import '../home/home_providers.dart';
import '../notifications/notification_providers.dart';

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
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        children: const [
          _NotificationTile(),
          InterestRegionTile(),
          _SubmitTile(),
          _PremiumTile(),
          _AboutTile(),
        ],
      ),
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
      title: const Text('알림'),
      trailing: _Trailing(
        text: switch (active) {
          true => '켜짐',
          false => '꺼짐',
          null => null,
        },
      ),
      onTap: () => context.go('/settings/notifications'),
    );
  }
}

/// C-03 관심 지역. 홈 지역 필터와 같은 저장값(LS-02)을 구독하고,
/// 누르면 같은 지역 선택 시트(SCR-017)를 엽니다.
class InterestRegionTile extends ConsumerWidget {
  const InterestRegionTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = Regions.summary(ref.watch(selectedRegionsProvider));
    return ListTile(
      title: const Text('관심 지역'),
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
      title: const Text('행사 제보하기'),
      trailing: const _Trailing(),
      onTap: () => context.push('/submit'),
    );
  }
}

/// C-05 프리미엄 + "준비 중" 칩 (SCR-009)
class _PremiumTile extends StatelessWidget {
  const _PremiumTile();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ListTile(
      title: Row(
        children: [
          const Text('프리미엄'),
          const SizedBox(width: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: colors.borderStrong),
              borderRadius: const BorderRadius.all(Radius.circular(4)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              child: Text(
                '준비 중',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: colors.text2),
              ),
            ),
          ),
        ],
      ),
      trailing: const _Trailing(),
      onTap: () => context.go('/settings/premium'),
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
      title: const Text('앱 정보'),
      trailing: _Trailing(text: version == null ? null : 'v$version'),
      onTap: () => context.go('/settings/about'),
    );
  }
}
