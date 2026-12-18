import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../notifications/notification_gateways.dart';
import '../notifications/notification_providers.dart';
import '../push/push_gateway.dart';
import '../../core/app_language.dart';

/// 행사명 최대 길이 (firestore.rules·db.md 2-7과 같음)
const submissionTitleMax = 50;

/// 링크 정리 (SCR-016 UC-05): 앞뒤 공백을 지우고, 주소처럼 보이는데 http(s)://가 없으면 https://를 붙입니다.
/// 주소로 볼 수 없으면 null (UC-02 "인스타에서 봤어요").
String? normalizeLink(String raw) {
  var text = raw.trim();
  if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
  if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(text)) {
    if (text.contains('://')) return null; // ftp:// 등
    text = 'https://$text';
  }
  final uri = Uri.tryParse(text);
  if (uri == null || !uri.host.contains('.') || uri.host.startsWith('.')) {
    return null;
  }
  // 규칙은 소문자 http(s)://만 받습니다
  return text.replaceFirstMapped(
    RegExp(r'^https?://', caseSensitive: false),
    (m) => m[0]!.toLowerCase(),
  );
}

/// API-007 행사 제보. 위젯은 이것만 부르고, 테스트는 가짜로 바꿉니다.
abstract interface class SubmissionGateway {
  /// 보냈으면 true. [region]이 null이면 "잘 모르겠어요".
  Future<bool> submit({
    required String title,
    required String url,
    String? region,
  });
}

class FirestoreSubmissionGateway implements SubmissionGateway {
  FirestoreSubmissionGateway(this._ref);
  final Ref _ref;

  /// 오프라인이면 Firestore 쓰기가 끝나지 않으므로 이 시간이 지나면 실패로 봅니다.
  static const timeout = Duration(seconds: 10);

  @override
  Future<bool> submit({
    required String title,
    required String url,
    String? region,
  }) async {
    final uid = _ref.read(uidProvider).value;
    if (uid == null) return false;
    try {
      await _ref
          .read(firestoreProvider)
          .collection('submissions')
          .add({
            'uid': uid,
            'title': title,
            'url': url,
            'region': region ?? 'unknown',
            'status': 'pending',
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(timeout);
    } on FirebaseException {
      return false;
    } on TimeoutException {
      return false;
    }
    // 등록 완료 알림용 푸시 주소 (PUSH-01). 실패해도 제보는 성공이고, 기다리지 않습니다.
    unawaited(_ref.read(pushTokenRegistrarProvider).register());
    return true;
  }
}

final submissionGatewayProvider = Provider<SubmissionGateway>(
  FirestoreSubmissionGateway.new,
);

/// 기기 푸시 주소 (FCM 설치 ID, FID). 테스트는 가짜로 바꿉니다.
abstract interface class PushTokenSource {
  Future<String?> token();
}

class FcmPushTokenSource implements PushTokenSource {
  const FcmPushTokenSource();

  @override
  Future<String?> token() async {
    Future<String>? fid;
    try {
      // firebase_messaging 17: getToken 대신 register() → onRegistered로 FID를 받습니다.
      // iOS는 APNs 키가 Firebase에 올라가 있어야 등록됩니다 (안 되면 시간 초과 → null).
      await waitForApnsToken();
      final messaging = FirebaseMessaging.instance;
      fid = messaging.onRegistered.first.timeout(const Duration(seconds: 10));
      await messaging.register();
      return await fid;
    } catch (e) {
      // register()가 먼저 실패하면 기다리던 fid가 10초 뒤 혼자 시간 초과를 냅니다.
      // 그대로 두면 받을 곳 없는 오류가 Crashlytics에 치명적 오류로 기록되므로 버립니다.
      fid?.ignore();
      debugPrint('푸시 등록 실패: $e');
      return null;
    }
  }
}

final pushTokenSourceProvider = Provider<PushTokenSource>(
  (_) => const FcmPushTokenSource(),
);

/// PUSH-01: 알림이 허용돼 있을 때만 FID를 `users/{uid}.fcmFid`에 저장합니다.
/// 권한을 새로 묻지 않습니다 (UC-04: 거부 상태면 조용히 건너뜀).
/// 제보할 때와, 앱을 켠 날 하루 한 번(PushCenter.registerDevice) 부릅니다.
/// 저장했으면 true.
class PushTokenRegistrar {
  PushTokenRegistrar(this._ref);
  final Ref _ref;

  String? _language() {
    try {
      return _ref.read(l10nProvider).localeName;
    } catch (_) {
      return null;
    }
  }

  Future<bool> register() async {
    try {
      final uid = _ref.read(uidProvider).value;
      if (uid == null) return false;
      final permission = await _ref.read(permissionGatewayProvider).status();
      if (permission != NotiPermission.granted) return false;
      final token = await _ref.read(pushTokenSourceProvider).token();
      if (token == null) return false;
      await _ref.read(firestoreProvider).doc('users/$uid').set({
        'fcmFid': token,
        'fcmFidAt': FieldValue.serverTimestamp(),
        // 개별 푸시(제보 등록 알림) 언어 (다국어 3단계): ko·en·ja·zh·zh_Hant. 못 정하면 넣지 않음(서버는 한국어)
        'lang': ?_language(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('푸시 토큰 저장 실패: $e');
      return false;
    }
  }
}

final pushTokenRegistrarProvider = Provider<PushTokenRegistrar>(
  PushTokenRegistrar.new,
);
