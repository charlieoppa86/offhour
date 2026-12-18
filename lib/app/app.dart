import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/notifications/notification_providers.dart';
import '../features/push/push_banner.dart';
import '../features/push/push_open.dart';
import '../features/push/push_providers.dart';
import '../features/splash/startup_providers.dart';
import '../core/analytics.dart';
import '../core/app_language.dart';
import '../core/providers.dart';
import '../l10n/l10n.dart';
import '../theme/offhour_theme.dart';
import 'router.dart';
import '../core/local_keys.dart';

/// 앱 전체 토스트·푸시 배너를 띄우는 곳 (화면 전환과 상관없이 보임)
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

class OffhourApp extends ConsumerStatefulWidget {
  const OffhourApp({super.key});

  @override
  ConsumerState<OffhourApp> createState() => _OffhourAppState();
}

class _OffhourAppState extends ConsumerState<OffhourApp>
    with WidgetsBindingObserver {
  /// 휴대폰 설정에서 언어를 바꾸면 "기기 설정 따르기"인 앱도 바로 따라감
  @override
  void didChangeLocales(List<Locale>? locales) {
    if (locales != null) {
      ref.read(deviceLocalesProvider.notifier).update(locales);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 스플래시(SCR-001): 홈 첫 화면 데이터가 준비되면(최대 startupTimeout) 다음 화면으로.
    ref.listenManual(startupProvider, (_, next) {
      if (next.isLoading || _started) return;
      _started = true;
      final router = ref.read(routerProvider);
      router.go(firstScreenAfterSplash(ref.read(sharedPreferencesProvider)));
      // 다음 화면을 그린 뒤에 시작 (architecture.md 4-2). 알림·푸시로 켜진 경우
      // 행사 상세가 스플래시가 아니라 홈 위에 열리도록 이동한 다음에 시작합니다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startServices();
      });
    }, fireImmediately: true);
  }

  bool _started = false;

  /// 알림 플러그인 준비 → 종료 알림 예약 동기화, 그리고 푸시.
  void _startServices() {
    _trackScreens();
    final scheduler = ref.read(reminderSchedulerProvider);
    // 알림을 누르면 행사 상세로 (알림으로 앱이 켜진 경우 포함)
    scheduler.init(
      onOpen: (eventId) {
        ref.read(analyticsProvider).notificationOpen(NotiOpenType.reminder);
        ref.read(routerProvider).push('/event/$eventId');
      },
    );
    // 찜·알림 켜기·권한이 바뀌어 "있어야 할 알림"이 달라질 때만 예약을 통째로 교체 (NOTI-01)
    ref.listenManual(reminderPlanProvider, (_, plan) {
      if (plan != null) scheduler.apply(plan);
    }, fireImmediately: true);
    _startPush();
  }

  AppLifecycleListener? _pushResume;
  String? _lastScreen;

  /// app_open 한 번, 그 뒤 화면이 바뀔 때마다 screen_view (상세면 event_view도).
  /// iOS·안드로이드의 자동 화면 기록은 Flutter 화면을 구분하지 못해 꺼 두고
  /// (Info.plist·AndroidManifest), 라우터 주소로 직접 기록합니다.
  void _trackScreens() {
    final analytics = ref.read(analyticsProvider);
    analytics.appOpen();
    final router = ref.read(routerProvider);
    void onRoute() {
      final state = router.state;
      final screen = state.fullPath;
      final key = state.uri.toString();
      if (screen == null || key == _lastScreen) return;
      _lastScreen = key;
      analytics.screenView(screen);
      if (state.pathParameters['eventId'] case final id?
          when screen == '/event/:eventId') {
        analytics.eventView(id);
      }
    }

    router.routerDelegate.addListener(onRoute);
    _untrackScreens = () => router.routerDelegate.removeListener(onRoute);
    onRoute();
  }

  VoidCallback? _untrackScreens;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _untrackScreens?.call();
    _pushResume?.dispose();
    super.dispose();
  }

  /// FCM 받기·누르기 (PUSH-02), 토픽 구독 (PUSH-03), 개별 발송 주소 저장 (PUSH-01).
  void _startPush() {
    final router = ref.read(routerProvider);
    final center = ref.read(pushCenterProvider);
    center.start(
      open: (link) {
        ref.read(analyticsProvider).notificationOpen(NotiOpenType.push);
        openPushLink(router, link);
      },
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
    // 앱 언어가 바뀌면 개별 푸시 언어(users.lang)를 바로 다시 저장하고, 분석에 언어 기록 (다국어 3단계)
    ref.listenManual(l10nProvider, (prev, next) {
      ref.read(analyticsProvider).setLanguage(next.localeName);
      if (prev == null || prev.localeName == next.localeName) return;
      ref.read(sharedPreferencesProvider).remove(LocalKeys.pushFidDay);
      if (ref.read(pushDeviceReadyProvider)) center.registerDevice();
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      scaffoldMessengerKey: rootMessengerKey,
      onGenerateTitle: (context) => context.l10n.appName,
      debugShowCheckedModeBanner: false,
      theme: buildOffhourDarkTheme(),
      darkTheme: buildOffhourDarkTheme(),
      themeMode: ThemeMode.dark, // MVP는 다크 전용 (DESIGN.md)
      // 앱 언어 (2026-12-18): 앱 안에서 고른 언어 → 없으면 기기 언어 (core/app_language.dart)
      locale: ref.watch(appLanguageProvider).locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: ref.watch(routerProvider),
      // 글자 크기는 휴대폰 설정을 따르되 최대 200% (DESIGN.md 2-2)
      builder: (context, child) =>
          MediaQuery.withClampedTextScaling(maxScaleFactor: 2.0, child: child!),
    );
  }
}
