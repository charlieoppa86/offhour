import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'seoul_time.dart';

/// main()에서 미리 읽어 overrideWithValue로 넣습니다.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('main()에서 override 필요'),
);

/// Firebase 진입점. 테스트에서는 override 합니다.
final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

/// 로그인한 사용자 UID (익명 포함). 로그인 전·실패 시 null.
final uidProvider = StreamProvider<String?>(
  (ref) => FirebaseAuth.instance.authStateChanges().map((u) => u?.uid),
);

/// 서울 기준 오늘. 자정에 한 번만 바뀌므로, D-n 배지처럼 날짜에 기대는 위젯은
/// 이 값을 구독하면 하루 한 번만 다시 그려집니다.
final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);

class TodayNotifier extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    _schedule();
    ref.onDispose(() => _timer?.cancel());
    return SeoulTime.today();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(SeoulTime.untilMidnight(), () {
      state = SeoulTime.today();
      _schedule();
    });
  }
}
