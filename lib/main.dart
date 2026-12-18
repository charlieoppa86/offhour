import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/auth.dart';
import 'core/providers.dart';
import 'features/push/push_gateway.dart';
import 'firebase_options.dart';

/// 시작 속도 원칙 (docs/architecture.md 4절)
/// 1. 첫 화면에 꼭 필요한 것만 기다리고, 그것들은 동시에 시작합니다.
/// 2. 로그인·오류 수집 설정처럼 첫 화면과 상관없는 일은 기다리지 않습니다.
/// 3. 홈 첫 화면 데이터는 Flutter 스플래시(SCR-001)에서 기다립니다 (최소 2.5초·최대 8초, 4-3).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final (_, prefs, _) = await (
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
    SharedPreferences.getInstance(),
    initializeDateFormatting(), // 모든 언어의 날짜 형식 (다국어, 2026-12-18)
  ).wait;

  // 앱 오류 자동 수집. 디버그 빌드에서는 보내지 않음.
  // 분석 이벤트도 같은 기준: 개발 중 기록이 실제 사용 통계에 섞이지 않게.
  unawaited(
    FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(!kDebugMode),
  );
  unawaited(
    FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(!kDebugMode),
  );
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // 앱이 백그라운드이거나 꺼져 있을 때 온 푸시 (PUSH-02). 처리 함수만 등록하고 기다릴 것은 없음.
  FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);

  // AUTH-01: 기다리지 않음. 홈의 행사 데이터는 로그인 없이 읽고,
  // 찜처럼 로그인이 필요한 곳은 uidProvider가 준비되면 자동으로 이어집니다.
  unawaited(ensureAnonymousSignIn());

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const OffhourApp(),
    ),
  );
}
