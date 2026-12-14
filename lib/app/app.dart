import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/notifications/notification_providers.dart';
import '../features/push/push_banner.dart';
import '../features/push/push_open.dart';
import '../features/push/push_providers.dart';
import '../theme/offhour_theme.dart';
import 'router.dart';

/// 앱 전체 토스트·푸시 배너를 띄우는 곳 (화면 전환과 상관없이 보임)
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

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
      _startPush();
    });
  }

  AppLifecycleListener? _pushResume;

  @override
  void dispose() {
    _pushResume?.dispose();
    super.dispose();
  }

  /// FCM 받기·누르기 (PUSH-02), 토픽 구독 (PUSH-03), 개별 발송 주소 저장 (PUSH-01).
  void _startPush() {
    final router = ref.read(routerProvider);
    final center = ref.read(pushCenterProvider);
    center.start(
      open: (link) => openPushLink(router, link),
      banner: (m) => showPushBanner(
        rootMessengerKey.currentState,
        m,
        onOpen: m.link == null
            ? null
            : () {
                ref.read(pushInboxProvider.notifier).markRead(m.id);
                openPushLink(router, m.link!);
              },
      ),
    );
    // 권한·관심 지역·소식 알림 켜기가 바뀌어 구독할 토픽이 달라질 때만
    final topics = ref.read(pushTopicSyncProvider);
    ref.listenManual(pushTopicsProvider, (_, want) {
      if (want != null) topics.apply(want);
    }, fireImmediately: true);
    // 지난번에 실패한 구독(예: iOS APNs 토큰이 늦게 옴)은 앱으로 돌아올 때 다시 시도 (같으면 아무것도 안 함)
    _pushResume = AppLifecycleListener(
      onResume: () {
        if (ref.read(pushTopicsProvider) case final want?) topics.apply(want);
        if (ref.read(pushDeviceReadyProvider)) center.registerDevice();
      },
    );
    ref.listenManual(pushDeviceReadyProvider, (_, ready) {
      if (ready) center.registerDevice();
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      scaffoldMessengerKey: rootMessengerKey,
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
