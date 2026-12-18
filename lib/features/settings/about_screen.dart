import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_links.dart';
import '../event_detail/external_actions.dart';
import '../../l10n/l10n.dart';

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
      final failed = context.l10n.docOpenFailed;
      final ok = await ref.read(externalActionsProvider).openInApp(uri);
      if (!ok) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(failed),
              duration: const Duration(seconds: 2),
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
      appBar: AppBar(title: Text(context.l10n.aboutApp)),
      body: ListView(
        children: [
          ListTile(title: Text(context.l10n.version), trailing: Text(version)),
          const Divider(height: 1),
          doc(
            context.l10n.terms,
            AppLinks.legal('terms', context.l10n.localeName),
          ),
          doc(
            context.l10n.privacyPolicy,
            AppLinks.legal('privacy', context.l10n.localeName),
          ),
          doc(
            context.l10n.dataSources,
            AppLinks.legal('sources', context.l10n.localeName),
          ),
          ListTile(
            title: Text(context.l10n.openSourceLicenses),
            trailing: const Icon(Symbols.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: context.l10n.appName,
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
      title: Text(context.l10n.contactUs),
      subtitle: Text(email),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final version = ref.read(appBuildProvider).value ?? '-';
        final copied = context.l10n.emailCopied;
        final mail = Uri(
          scheme: 'mailto',
          path: email,
          query:
              'subject=${Uri.encodeComponent(context.l10n.contactSubject)}'
              '&body=${Uri.encodeComponent('\n\n---\n${context.l10n.contactBodyVersion(version)}')}',
        );
        if (await ref.read(externalActionsProvider).open(mail)) return;
        await Clipboard.setData(ClipboardData(text: email));
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(copied),
              duration: const Duration(seconds: 2),
            ),
          );
      },
    );
  }
}
