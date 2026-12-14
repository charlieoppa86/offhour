import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'push_inbox_store.dart';
import 'push_message.dart';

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
            const AndroidNotificationChannel(
              pushNewsChannelId,
              '소식·공지',
              description: '관심 지역 새 행사 소식과 오프아워 공지',
              importance: Importance.high,
            ),
          );
    }
    // iOS: 앱을 보고 있을 때는 휴대폰 알림 대신 앱 안 배너로 보여 줍니다 (Android는 원래 안 뜸).
    await _messaging.setForegroundNotificationPresentationOptions();
  }

  @override
  Future<void> subscribe(String topic) => _messaging.subscribeToTopic(topic);

  @override
  Future<void> unsubscribe(String topic) =>
      _messaging.unsubscribeFromTopic(topic);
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
