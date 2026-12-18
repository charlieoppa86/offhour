import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'push_inbox_store.dart';
import 'push_message.dart';
import '../../core/app_language.dart';
import '../../l10n/app_localizations.dart';

/// Android 소식·공지 채널 (functions/src/admin/push.ts `NEWS_CHANNEL`과 같음).
/// AndroidManifest의 기본 채널로도 지정해, 앱이 꺼져 있을 때 온 푸시도 이 채널로 뜹니다.
const pushNewsChannelId = 'news';

/// FCM 연결 (PUSH-02·03). 위젯·상태는 이것만 부르고, 테스트는 가짜로 바꿉니다.
abstract interface class PushGateway {
  /// 앱을 보고 있을 때 온 푸시 (휴대폰 알림은 뜨지 않음 → 앱 안 배너로)
  Stream<PushMessage> get foreground;

  /// 백그라운드에서 휴대폰 알림을 눌러 앱으로 돌아왔을 때
  Stream<PushMessage> get opened;

  /// 꺼진 앱을 푸시 알림으로 켰을 때 그 푸시 (한 번만)
  Future<PushMessage?> initial();

  /// 채널·앱 사용 중 표시 방식 준비. 첫 화면을 그린 뒤 한 번 부릅니다.
  Future<void> prepare();

  Future<void> subscribe(String topic);
  Future<void> unsubscribe(String topic);
}

/// iOS: 토픽 구독·주소 등록은 APNs 토큰을 받은 뒤에만 됩니다. 알림을 막 허용한 직후에는
/// 토큰이 조금 늦게 오므로 [timeout]까지 기다립니다. 끝내 없으면 예외 → 다음에 다시 시도.
/// (시뮬레이터는 APNs 토큰을 받지 못하는 경우가 많습니다.)
Future<void> waitForApnsToken({
  Duration timeout = const Duration(seconds: 10),
}) async {
  if (defaultTargetPlatform != TargetPlatform.iOS) return;
  final messaging = FirebaseMessaging.instance;
  final deadline = DateTime.now().add(timeout);
  while (await messaging.getAPNSToken() == null) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('APNs 토큰을 아직 받지 못했어요');
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
}

PushMessage? _fromRemote(RemoteMessage m) => PushMessage.from(
  id: m.messageId,
  title: m.notification?.title ?? m.data['title'] as String?,
  body: m.notification?.body ?? m.data['body'] as String?,
  data: m.data,
  receivedAt: m.sentTime ?? DateTime.now(),
);

class FcmPushGateway implements PushGateway {
  FcmPushGateway();

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  Stream<PushMessage> get foreground => FirebaseMessaging.onMessage
      .map(_fromRemote)
      .where((m) => m != null)
      .cast();

  @override
  Stream<PushMessage> get opened => FirebaseMessaging.onMessageOpenedApp
      .map(_fromRemote)
      .where((m) => m != null)
      .cast();

  @override
  Future<PushMessage?> initial() async {
    final m = await _messaging.getInitialMessage();
    return m == null ? null : _fromRemote(m);
  }

  @override
  Future<void> prepare() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      await FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            AndroidNotificationChannel(
              pushNewsChannelId,
              _channelL10n.pushChannelName,
              description: _channelL10n.pushChannelDescription,
              importance: Importance.high,
            ),
          );
    }
    // iOS: 앱을 보고 있을 때는 휴대폰 알림 대신 앱 안 배너로 보여 줍니다 (Android는 원래 안 뜸).
    await _messaging.setForegroundNotificationPresentationOptions();
  }

  @override
  Future<void> subscribe(String topic) async {
    await waitForApnsToken();
    await _messaging.subscribeToTopic(topic);
  }

  @override
  Future<void> unsubscribe(String topic) async {
    await waitForApnsToken();
    await _messaging.unsubscribeFromTopic(topic);
  }
}

/// 앱이 백그라운드이거나 꺼져 있을 때 온 푸시 (별도 isolate에서 실행).
/// 휴대폰 알림은 운영체제가 띄우므로, 여기서는 받은 알림함(LS-15)에 적어 두기만 합니다.
/// 앱으로 돌아오면 알림함 Notifier가 저장소를 다시 읽어 바로 반영합니다.
@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage message) async {
  final m = _fromRemote(message);
  if (m == null) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final store = PushInboxStore(prefs);
    await store.save(PushInboxStore.insert(store.load(), m));
  } catch (e) {
    debugPrint('백그라운드 푸시 기록 실패: $e');
  }
}

/// 푸시 알림 채널 이름 (휴대폰 설정에 보임): 앱 시작 때 한 번 만들므로 기기 언어로 (다국어, 2026-12-18)
AppLocalizations get _channelL10n => lookupAppLocalizations(
  AppLanguage.resolve(PlatformDispatcher.instance.locales).locale,
);
