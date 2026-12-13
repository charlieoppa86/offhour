import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_links.dart';
import '../event_detail/external_actions.dart';

/// "1.0.0 (12)" — 버전과 빌드 번호. 읽지 못하면 오류(화면엔 "-").
final appBuildProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (${info.buildNumber})';
});

/// SCR-010 앱 정보.
///
/// 이용약관·개인정보 처리방침·데이터 출처(SCR-011~013)는 GitHub Pages의 같은 문서를
/// 앱 안 브라우저로 엽니다. 스토어 심사용 공개 주소와 앱이 보여 주는 내용이 늘 같습니다.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final build = ref.watch(appBuildProvider);
    final version = switch (build) {
      AsyncData(:final value) => value,
      AsyncError() => '-',
      _ => '',
    };

    Future<void> openDoc(Uri uri) async {
      final messenger = ScaffoldMessenger.of(context);
      final ok = await ref.read(externalActionsProvider).openInApp(uri);
      if (!ok) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('문서를 열지 못했어요. 인터넷 연결을 확인해 주세요'),
              duration: Duration(seconds: 2),
            ),
          );
      }
    }

    Widget doc(String title, Uri uri) => ListTile(
      title: Text(title),
      trailing: const Icon(Symbols.chevron_right),
      onTap: () => openDoc(uri),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('앱 정보')),
      body: ListView(
        children: [
          ListTile(title: const Text('버전'), trailing: Text(version)),
          const Divider(height: 1),
          doc('이용약관', AppLinks.terms),
          doc('개인정보 처리방침', AppLinks.privacy),
          doc('데이터 출처', AppLinks.sources),
          ListTile(
            title: const Text('오픈소스 라이선스'),
            trailing: const Icon(Symbols.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: '오프아워',
              applicationVersion: build.value,
            ),
          ),
          if (AppLinks.supportEmail.isNotEmpty) ...[
            const Divider(height: 1),
            const _ContactTile(email: AppLinks.supportEmail),
          ],
        ],
      ),
    );
  }
}

/// C-04 문의하기: 메일 앱을 열고, 없으면 주소를 복사합니다.
class _ContactTile extends ConsumerWidget {
  const _ContactTile({required this.email});

  final String email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      title: const Text('문의하기'),
      subtitle: Text(email),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final version = ref.read(appBuildProvider).value ?? '-';
        final mail = Uri(
          scheme: 'mailto',
          path: email,
          query:
              'subject=${Uri.encodeComponent('[오프아워 문의]')}'
              '&body=${Uri.encodeComponent('\n\n---\n앱 버전: $version')}',
        );
        if (await ref.read(externalActionsProvider).open(mail)) return;
        await Clipboard.setData(ClipboardData(text: email));
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('메일 주소를 복사했어요'),
              duration: Duration(seconds: 2),
            ),
          );
      },
    );
  }
}
