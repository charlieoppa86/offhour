import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../settings/settings_screen.dart';

/// 피드백 최대 길이 (firestore.rules·db.md 2-11과 같음)
const feedbackMax = 1000;

/// 설정 > 피드백 보내기. 위젯은 이것만 부르고, 테스트는 가짜로 바꿉니다.
/// `feedback/{autoId}`에 저장하면 관리자 웹 `/feedback`(ADM-08)에서 봅니다.
abstract interface class FeedbackGateway {
  /// 보냈으면 true
  Future<bool> send(String text);
}

class FirestoreFeedbackGateway implements FeedbackGateway {
  FirestoreFeedbackGateway(this._ref);
  final Ref _ref;

  /// 오프라인이면 Firestore 쓰기가 끝나지 않으므로 이 시간이 지나면 실패로 봅니다.
  static const timeout = Duration(seconds: 10);

  @override
  Future<bool> send(String text) async {
    final uid = _ref.read(uidProvider).value;
    if (uid == null) return false;
    final version = await _ref
        .read(appVersionProvider.future)
        .then<String?>((v) => v)
        .catchError((_) => null);
    try {
      await _ref
          .read(firestoreProvider)
          .collection('feedback')
          .add({
            'uid': uid,
            'text': text,
            'platform': defaultTargetPlatform.name,
            'appVersion': ?version,
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(timeout);
      return true;
    } on FirebaseException {
      return false;
    } on TimeoutException {
      return false;
    }
  }
}

final feedbackGatewayProvider = Provider<FeedbackGateway>(
  FirestoreFeedbackGateway.new,
);
