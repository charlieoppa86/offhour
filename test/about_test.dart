import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offhour/app/app.dart';
import 'package:offhour/core/app_links.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/features/settings/about_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  testWidgets('앱 정보: 버전 표시, 문서는 GitHub Pages 주소를 앱 안 브라우저로', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_done': true});
    PackageInfo.setMockInitialValues(
      appName: '오프아워',
      packageName: 'app.offhour',
      version: '1.0.0',
      buildNumber: '12',
      buildSignature: '',
    );
    final prefs = await SharedPreferences.getInstance();
    final external = FakeExternalActions();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...fakeBackend(external: external),
        ],
        child: const OffhourApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, '설정'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '앱 정보'));
    await tester.pumpAndSettle();

    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.text('1.0.0 (12)'), findsOneWidget);
    // 문의하기: 메일 앱으로 (제목·앱 버전 미리 채움)
    await tester.tap(find.text('문의하기'));
    await tester.pump();
    expect(external.opened.single.scheme, 'mailto');
    expect(external.opened.single.path, AppLinks.supportEmail);

    await tester.tap(find.text('개인정보 처리방침'));
    await tester.tap(find.text('이용약관'));
    await tester.tap(find.text('데이터 출처'));
    await tester.pump();
    expect(external.openedInApp, [
      Uri.parse('https://charlieoppa86.github.io/offhour/privacy/'),
      AppLinks.terms,
      AppLinks.sources,
    ]);

    await tester.tap(find.text('오픈소스 라이선스'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
