import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 분석 이벤트 (prd 0-2 "분석 이벤트", blueprint 7-3). 화면·위젯은 이것만 부르고,
/// 테스트는 가짜로 바꿔 무엇을 기록했는지 확인합니다 (architecture.md 2-10).
///
/// 기록은 기다리지 않고, 실패해도 앱 동작에 영향을 주지 않습니다.
/// `notification_open`은 Google Analytics 예약 이름이라 `noti_open`으로 기록합니다.
abstract interface class Analytics {
  /// 스플래시를 지나 첫 화면에 들어갔을 때 (`app_open`)
  void appOpen();

  /// 화면 이동. [screen]은 라우트 틀(`/event/:eventId`)이라 행사 ID가 들어가지 않습니다.
  void screenView(String screen);

  /// 행사 상세를 열었을 때 (`event_view`)
  void eventView(String eventId);

  /// 찜했을 때 (`event_save`, 찜 취소는 기록하지 않음)
  void eventSave(String eventId, String category);

  /// 상세에서 공유를 눌렀을 때 (`share_click`)
  void shareClick(String eventId);

  /// 알림을 눌러 앱으로 들어왔을 때 (`noti_open`). [type]: reminder(종료 알림) | push
  void notificationOpen(NotiOpenType type);

  /// 사용자 속성 app_language (다국어, 언어별 재방문율을 보려고)
  void setLanguage(String lang);
}

enum NotiOpenType { reminder, push }

class FirebaseAnalyticsGateway implements Analytics {
  FirebaseAnalyticsGateway([FirebaseAnalytics? analytics])
    : _a = analytics ?? FirebaseAnalytics.instance;
  final FirebaseAnalytics _a;

  void _send(Future<void> Function() call) {
    unawaited(call().catchError((Object e) => debugPrint('분석 기록 실패: $e')));
  }

  @override
  void appOpen() => _send(_a.logAppOpen);

  @override
  void screenView(String screen) =>
      _send(() => _a.logScreenView(screenName: screen, screenClass: screen));

  @override
  void eventView(String eventId) => _send(
    () => _a.logEvent(name: 'event_view', parameters: {'event_id': eventId}),
  );

  @override
  void eventSave(String eventId, String category) => _send(
    () => _a.logEvent(
      name: 'event_save',
      parameters: {'event_id': eventId, 'category': category},
    ),
  );

  @override
  void shareClick(String eventId) => _send(
    () => _a.logEvent(name: 'share_click', parameters: {'event_id': eventId}),
  );

  @override
  void notificationOpen(NotiOpenType type) => _send(
    () => _a.logEvent(name: 'noti_open', parameters: {'type': type.name}),
  );

  @override
  void setLanguage(String lang) =>
      _send(() => _a.setUserProperty(name: 'app_language', value: lang));
}

final analyticsProvider = Provider<Analytics>(
  (_) => FirebaseAnalyticsGateway(),
);
