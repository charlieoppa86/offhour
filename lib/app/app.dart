import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/notifications/notification_providers.dart';
import '../theme/offhour_theme.dart';
import 'router.dart';

class OffhourApp extends ConsumerStatefulWidget {
  const OffhourApp({super.key});

  @override
  ConsumerState<OffhourApp> createState() => _OffhourAppState();
}

class _OffhourAppState extends ConsumerState<OffhourApp> {
  @override
  void initState() {
    super.initState();
    // 첫 화면을 그린 뒤에 시작 (architecture.md 4-2): 알림 플러그인 준비 → 종료 알림 예약 동기화.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final scheduler = ref.read(reminderSchedulerProvider);
      // 알림을 누르면 행사 상세로 (알림으로 앱이 켜진 경우 포함)
      scheduler.init(
        onOpen: (eventId) => ref.read(routerProvider).push('/event/$eventId'),
      );
      // 찜·알림 켜기·권한이 바뀌어 "있어야 할 알림"이 달라질 때만 예약을 통째로 교체 (NOTI-01)
      ref.listenManual(reminderPlanProvider, (_, plan) {
        if (plan != null) scheduler.apply(plan);
      }, fireImmediately: true);
    });
  }

  @override
  Widget build(BuildContext context) {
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
