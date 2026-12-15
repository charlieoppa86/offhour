import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/calendar_repository.dart';
import '../home/home_providers.dart';
import '../saves/saves_providers.dart';

/// 스플래시(SCR-001)를 보여 주는 최소 시간. 데이터가 빨리 와도 로고를 이만큼은 보여 줍니다.
const startupMinDuration = Duration(milliseconds: 2500);

/// 스플래시(SCR-001)에서 기다리는 최대 시간. 오프라인이어도 여기서 멈추지 않고
/// 다음 화면으로 갑니다 (홈이 캐시·에러 뷰로 이어받음, prd UC-03).
const startupTimeout = Duration(seconds: 8);

/// 그 달 묶음을 서버에서 한 번 새로 받아 옵니다. 받은 문서는 휴대폰 캐시에 들어가
/// [calendarMonthProvider]가 오래된 캐시 대신 최신 내용으로 시작합니다.
/// 테스트에서는 아무것도 하지 않도록 override 합니다.
final calendarServerRefreshProvider = Provider<Future<void> Function(String)>((
  ref,
) {
  final db = ref.watch(firestoreProvider);
  return (month) =>
      db.doc('calendars/$month').get(const GetOptions(source: Source.server));
});

/// 홈 첫 화면에 필요한 데이터가 준비되고 [startupMinDuration]이 지나면 끝납니다.
/// 데이터가 늦으면 그만큼 더 기다리고(실패해도 끝남), 최대 [startupTimeout]까지입니다.
///
/// - 이번 달과 이번 주말이 걸친 달의 행사 묶음: 서버에서 새로 받은 뒤 구독 첫 값까지
///   (캘린더 보기는 이번 달, 리스트 보기는 오늘·이번 주말을 바로 그림)
/// - 찜 목록 첫 값 (하트가 비었다가 채워지는 깜빡임 없음)
final startupProvider = FutureProvider<void>((ref) async {
  final today = ref.read(todayProvider);
  final months = {
    SeoulTime.monthKey(today),
    SeoulTime.monthKey(weekendRange(today).to),
  };
  final refresh = ref.read(calendarServerRefreshProvider);

  Future<void> month(String m) async {
    try {
      await refresh(m);
    } catch (_) {
      // 오프라인 등: 캐시로 그림
    }
    await _settled(ref, calendarMonthProvider(m));
  }

  Future<void> saves() async {
    await _settled(ref, uidProvider);
    await _settled(ref, savedIdsProvider);
  }

  final minimum = Completer<void>();
  final minTimer = Timer(startupMinDuration, minimum.complete);
  ref.onDispose(minTimer.cancel);
  await Future.wait([
    _within(
      startupTimeout,
      Future.wait([for (final m in months) month(m), saves()]),
    ),
    minimum.future,
  ]);
});

/// provider가 첫 값(또는 오류)을 낼 때까지. 구독자가 없으면 Riverpod 3이
/// provider를 멈추므로 listen으로 기다립니다 (architecture.md 2절 테스트 주의).
Future<void> _settled<T>(Ref ref, ProviderListenable<AsyncValue<T>> p) {
  final done = Completer<void>();
  final sub = ref.listen(p, (_, next) {
    if (!next.isLoading && !done.isCompleted) done.complete();
  }, fireImmediately: true);
  return done.future.whenComplete(sub.close);
}

/// [work]가 끝나거나 [limit]이 지나면 끝납니다. 오류는 삼킵니다.
/// 타이머는 먼저 끝나면 바로 취소합니다 (테스트에 남은 타이머가 없게).
Future<void> _within(Duration limit, Future<void> work) {
  final done = Completer<void>();
  void finish() {
    if (!done.isCompleted) done.complete();
  }

  final timer = Timer(limit, finish);
  work.then((_) {}, onError: (_) {}).whenComplete(() {
    timer.cancel();
    finish();
  });
  return done.future;
}
