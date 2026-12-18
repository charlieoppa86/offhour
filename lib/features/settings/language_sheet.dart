import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_language.dart';
import '../../l10n/l10n.dart';

/// 언어 선택 바텀시트 (2026-12-18). 설정의 "언어"와 첫 화면의 언어 버튼이 함께 씁니다.
/// 각 언어는 그 언어로 쓰고(한국어 / English / 日本語 …), 맨 위는 "기기 설정 따르기".
/// 고르면 앱을 다시 켜지 않아도 바로 바뀝니다.
Future<void> showLanguageSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const LanguageSheet(),
    );

class LanguageSheet extends ConsumerWidget {
  const LanguageSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(languagePreferenceProvider);
    final l10n = context.l10n;
    void pick(AppLanguage? value) {
      ref.read(languagePreferenceProvider.notifier).set(value);
      Navigator.pop(context);
    }

    Widget option(String title, AppLanguage? value, {String? subtitle}) =>
        ListTile(
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: chosen == value ? const Icon(Symbols.check) : null,
          selected: chosen == value,
          onTap: () => pick(value),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        );

    final device = AppLanguage.resolve(ref.watch(deviceLocalesProvider));
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                l10n.chooseLanguage,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            option(l10n.languageSystem, null, subtitle: device.nativeName),
            for (final lang in AppLanguage.values)
              option(lang.nativeName, lang),
          ],
        ),
      ),
    );
  }
}

/// 설정·첫 화면에 보이는 언어 항목 이름: "언어 · Language" (영어면 "Language"만).
/// 모르는 언어로 바뀌어도 찾을 수 있게 영어를 늘 함께 씁니다.
String languageItemTitle(AppLocalizations l10n) =>
    l10n.localeName == 'en' ? 'Language' : '${l10n.languageTitle} · Language';
