import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// AUTH-01 익명 로그인 (api.md 2절).
/// 이미 로그인돼 있으면 건너뛰고, 실패해도(오프라인 첫 실행 등) 앱은 그대로 진행합니다.
Future<void> ensureAnonymousSignIn({
  Duration timeout = const Duration(seconds: 2),
}) async {
  final auth = FirebaseAuth.instance;
  if (auth.currentUser != null) return;
  try {
    await auth.signInAnonymously().timeout(timeout);
  } catch (e) {
    // 연결되면 다음 실행·찜 시도 때 다시 시도합니다.
    debugPrint('익명 로그인 실패: $e');
  }
}

/// 스플래시가 부르는 로그인 동작. 테스트에서는 Firebase 없이 바꿔 끼웁니다.
final anonymousSignInProvider = Provider<Future<void> Function()>(
  (ref) => ensureAnonymousSignIn,
);
