import 'dart:async';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'ending_reminders.dart';

/// 휴대폰 알림 권한 상태 (SCR-008).
enum NotiPermission {
  /// 허용됨
  granted,

  /// 아직 안 물어봄 (요청하면 시스템 창이 뜸)
  requestable,

  /// 거부됨 → 휴대폰 설정에서만 켤 수 있음 (배너 + 토글 비활성)
  blocked,
}

/// 기기 권한 확인·요청. 테스트에서 바꿔 끼울 수 있게 감쌉니다.
abstract interface class PermissionGateway {
  Future<NotiPermission> status();
  Future<NotiPermission> request();
  Future<void> openSettings();
}

class PermissionHandlerGateway implements PermissionGateway {
  const PermissionHandlerGateway();

  /// iOS는 아직 안 물어봤을 때 denied, 거부한 뒤에는 permanentlyDenied를 돌려줍니다.
  /// 안드로이드 13 미만은 요청이 필요 없어 기기 설정 값(granted/denied)만 옵니다.
  static NotiPermission _map(ph.PermissionStatus s) => switch (s) {
    ph.PermissionStatus.granted ||
    ph.PermissionStatus.limited ||
    ph.PermissionStatus.provisional => NotiPermission.granted,
    ph.PermissionStatus.denied => NotiPermission.requestable,
    ph.PermissionStatus.permanentlyDenied ||
    ph.PermissionStatus.restricted => NotiPermission.blocked,
  };

  @override
  Future<NotiPermission> status() async =>
      _map(await ph.Permission.notification.status);

  @override
  Future<NotiPermission> request() async =>
      _map(await ph.Permission.notification.request());

  @override
  Future<void> openSettings() => ph.openAppSettings();
}

/// 종료 알림 예약 (NOTI-01). 테스트에서 바꿔 끼울 수 있게 감쌉니다.
abstract interface class ReminderScheduler {
  /// 알림을 눌렀을 때 [onOpen](행사 ID)을 부릅니다. 알림으로 앱이 켜진 경우도 포함.
  Future<void> init({required void Function(String eventId) onOpen});

  /// 예약된 종료 알림을 [plan]으로 통째로 바꿉니다 (빈 목록이면 전부 취소).
  Future<void> apply(IList<EndingReminder> plan);
}

class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  final _initialized = Completer<void>();
  tz.Location? _seoul;

  /// 작업을 하나씩 순서대로 처리합니다 (찜을 빠르게 여러 번 눌러도 섞이지 않게).
  Future<void> _queue = Future.value();

  /// 안드로이드 알림 채널(휴대폰 설정에 보이는 이름)은 예약할 때의 앱 언어로 (다국어, 2026-12-18)
  NotificationDetails _details(IList<EndingReminder> plan) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          'ending_reminder',
          plan.firstOrNull?.channelName ?? 'OFFHOUR',
          channelDescription: plan.firstOrNull?.channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      );

  @override
  Future<void> init({required void Function(String eventId) onOpen}) =>
      _ready ??= _init(onOpen).whenComplete(_initialized.complete);

  Future<void> _init(void Function(String eventId) onOpen) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // 권한은 알림 설정·알림 허용 안내(SCR-018)에서 따로 묻습니다.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload case final id? when id.isNotEmpty) onOpen(id);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      if (launch!.notificationResponse?.payload case final id?
          when id.isNotEmpty) {
        onOpen(id);
      }
    }
  }

  @override
  Future<void> apply(IList<EndingReminder> plan) =>
      _queue = _queue.then((_) => _apply(plan)).catchError((Object e) {
        debugPrint('종료 알림 예약 실패: $e');
      });

  Future<void> _apply(IList<EndingReminder> plan) async {
    await _initialized.future; // 앱 시작 때 init이 끝난 뒤에 예약
    // 시간대 DB는 처음 예약할 때만 읽습니다 (architecture.md 4-4).
    if (_seoul == null) {
      tzdata.initializeTimeZones();
      _seoul = tz.getLocation('Asia/Seoul');
    }
    await _plugin.cancelAllPendingNotifications();
    for (final r in plan) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        payload: r.eventId,
        scheduledDate: tz.TZDateTime.from(r.at, _seoul!),
        notificationDetails: _details(plan),
        // 정확한 시각 권한(SCHEDULE_EXACT_ALARM) 없이 예약. 몇 분 늦을 수 있음.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
