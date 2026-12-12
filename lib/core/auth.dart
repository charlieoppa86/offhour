import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// AUTH-01 익명 로그인 (api.md 2절).
/// 이미 로그인돼 있으면 건너뛰고, 실패해도(오프라인 첫 실행 등) 앱은 그대로 진행합니다.
/// 앱 시작을 막지 않도록 main()에서 기다리지 않고 부릅니다.
Future<void> ensureAnonymousSignIn() async {
  try {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) return;
    await auth.signInAnonymously();
  } catch (e) {
    // 연결되면 다음 실행 때 다시 시도합니다.
    debugPrint('익명 로그인 실패: $e');
  }
}
