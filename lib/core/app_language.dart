import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'local_keys.dart';
import 'providers.dart';

/// 앱 언어 (2026-12-18). 화면 이름은 그 언어로 씁니다 (모르는 언어로 바뀌어도 찾을 수 있게).
enum AppLanguage {
  ko(Locale('ko'), '한국어'),
  en(Locale('en'), 'English'),
  ja(Locale('ja'), '日本語'),
  zhHans(Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'), '简体中文'),
  zhHant(Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'), '繁體中文');

  const AppLanguage(this.locale, this.nativeName);
  final Locale locale;
  final String nativeName;

  /// 기기 저장소 값 (LS-20)
  String get code => name;

  static AppLanguage? fromCode(String? code) =>
      values.where((l) => l.code == code).firstOrNull;

  /// 기기 언어 목록 → 앱 언어. 앞에서부터 지원하는 첫 언어, 하나도 없으면 영어 (외국인일 가능성이 높아서).
  /// 중국어는 글자 체계로 나눔: 번체(Hant) 또는 대만·홍콩·마카오 → 번체, 그 밖 → 간체.
  static AppLanguage resolve(Iterable<Locale> device) {
    for (final l in device) {
      switch (l.languageCode) {
        case 'ko':
          return ko;
        case 'en':
          return en;
        case 'ja':
          return ja;
        case 'zh':
          final hant =
              l.scriptCode == 'Hant' ||
              (l.scriptCode == null &&
                  const {'TW', 'HK', 'MO'}.contains(l.countryCode));
          return hant ? zhHant : zhHans;
      }
    }
    return en;
  }
}

/// 기기 언어 목록. 휴대폰 설정에서 언어를 바꾸면 [DeviceLocalesNotifier.update]로 갱신 (OffhourApp).
/// 테스트에서는 한국어로 고정합니다 (test/helpers.dart).
final deviceLocalesProvider =
    NotifierProvider<DeviceLocalesNotifier, List<Locale>>(
      DeviceLocalesNotifier.new,
    );

class DeviceLocalesNotifier extends Notifier<List<Locale>> {
  @override
  List<Locale> build() => PlatformDispatcher.instance.locales;

  void update(List<Locale> locales) => state = locales;
}

/// LS-20 앱 안에서 고른 언어. null = "기기 설정 따르기" (기본)
final languagePreferenceProvider =
    NotifierProvider<LanguagePreferenceNotifier, AppLanguage?>(
      LanguagePreferenceNotifier.new,
    );

class LanguagePreferenceNotifier extends Notifier<AppLanguage?> {
  @override
  AppLanguage? build() => AppLanguage.fromCode(
    ref.read(sharedPreferencesProvider).getString(LocalKeys.appLanguage),
  );

  void set(AppLanguage? value) {
    state = value;
    final prefs = ref.read(sharedPreferencesProvider);
    if (value == null) {
      prefs.remove(LocalKeys.appLanguage);
    } else {
      prefs.setString(LocalKeys.appLanguage, value.code);
    }
  }
}

/// 지금 앱 언어: 앱 안에서 고른 언어 → 없으면 기기 언어로 결정. 앱을 다시 켜지 않아도 바로 바뀝니다.
final appLanguageProvider = Provider<AppLanguage>(
  (ref) =>
      ref.watch(languagePreferenceProvider) ??
      AppLanguage.resolve(ref.watch(deviceLocalesProvider)),
);

/// BuildContext 없이 문구가 필요한 곳(예약 알림·찜 안내 등)용. 언어가 바뀌면 다시 계산됩니다.
final l10nProvider = Provider<AppLocalizations>(
  (ref) => lookupAppLocalizations(ref.watch(appLanguageProvider).locale),
);
