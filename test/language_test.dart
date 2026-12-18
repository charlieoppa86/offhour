import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/app_language.dart';
import 'package:offhour/core/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 다국어 (2026-12-18): 기기 언어로 정하기, 언어 고르기
void main() {
  test('기기 언어 → 앱 언어: 지원 언어 중 앞의 것, 중국어는 간체·번체, 모르면 영어', () {
    AppLanguage r(List<Locale> l) => AppLanguage.resolve(l);
    expect(r(const [Locale('ko', 'KR')]), AppLanguage.ko);
    expect(r(const [Locale('fr'), Locale('ja', 'JP')]), AppLanguage.ja);
    expect(r(const [Locale('vi', 'VN')]), AppLanguage.en);
    expect(r(const []), AppLanguage.en);
    expect(r(const [Locale('zh', 'CN')]), AppLanguage.zhHans);
    expect(r(const [Locale('zh', 'TW')]), AppLanguage.zhHant);
    expect(r(const [Locale('zh', 'HK')]), AppLanguage.zhHant);
    expect(
      r(const [
        Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: 'SG',
        ),
      ]),
      AppLanguage.zhHant,
    );
    expect(
      r(const [
        Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hans',
          countryCode: 'HK',
        ),
      ]),
      AppLanguage.zhHans,
    );
  });

  Future<void> pump(
    WidgetTester tester,
    List<Locale> device, {
    Map<String, Object> prefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'home_view_mode': 'list',
      ...prefs,
    });
    final p = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(p),
          ...fakeBackend(
            months: {
              '2026-12': [ev('a', '2026-12-01', '2026-12-18')],
            },
            deviceLocales: device,
          ),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('영어 기기: 탭·목록 제목이 영어', (tester) async {
    await pump(tester, const [Locale('en', 'US')]);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Pop-up open Today (Dec 16) · 1'), findsOneWidget);
  });

  testWidgets('지원하지 않는 언어(베트남어) 기기는 영어로', (tester) async {
    await pump(tester, const [Locale('vi', 'VN')]);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('설정에서 일본어를 고르면 바로 바뀌고 저장, 기기 설정 따르기로 되돌림', (tester) async {
    await pump(tester, const [Locale('ko', 'KR')]);
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('언어 · Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('日本語'));
    await tester.pumpAndSettle();

    expect(find.text('設定'), findsWidgets);
    expect(find.text('言語 · Language'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_language'), 'ja');

    await tester.tap(find.text('言語 · Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('端末の設定に合わせる'));
    await tester.pumpAndSettle();
    expect(find.text('설정'), findsWidgets);
    expect(prefs.getString('app_language'), isNull);
  });

  testWidgets('저장한 언어(번체)가 기기 언어보다 우선', (tester) async {
    await pump(
      tester,
      const [Locale('ko', 'KR')],
      prefs: {'app_language': 'zhHant'},
    );
    expect(find.text('首頁'), findsOneWidget);
  });
}
