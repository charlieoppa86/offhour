import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/offhour_theme.dart';
import 'router.dart';

class OffhourApp extends ConsumerWidget {
  const OffhourApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: '오프아워',
      debugShowCheckedModeBanner: false,
      theme: buildOffhourDarkTheme(),
      darkTheme: buildOffhourDarkTheme(),
      themeMode: ThemeMode.dark, // MVP는 다크 전용 (DESIGN.md)
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
      // 글자 크기는 휴대폰 설정을 따르되 최대 200% (DESIGN.md 2-2)
      builder: (context, child) =>
          MediaQuery.withClampedTextScaling(maxScaleFactor: 2.0, child: child!),
    );
  }
}
