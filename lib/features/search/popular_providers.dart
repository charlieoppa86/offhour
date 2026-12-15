import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/event_summary.dart';

/// 검색 화면(SCR-005) 입력 전 "지금 많이 찜한 곳"에 보이는 개수
const popularShown = 5;

/// 한 번 받은 순위를 다시 받기까지 (서버 FN-04가 1시간마다 갱신)
const popularRefresh = Duration(hours: 1);

/// rankings/popular 읽기 (db.md 2-14). 위젯·상태는 이것만 부르고, 테스트는 가짜로 바꿉니다.
abstract interface class PopularRepository {
  Future<List<EventSummary>> fetch();
}

class FirestorePopularRepository implements PopularRepository {
  FirestorePopularRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Future<List<EventSummary>> fetch() async {
    final snap = await _db.doc('rankings/popular').get();
    final items = snap.data()?['items'] as List<dynamic>? ?? const [];
    final out = <EventSummary>[];
    for (final m in items) {
      try {
        out.add(EventSummary.fromMap(Map<String, dynamic>.from(m as Map)));
      } catch (_) {
        // 모양이 다른 항목은 건너뜀 (서버가 쓰는 문서라 드묾)
      }
    }
    return out;
  }
}

final popularRepositoryProvider = Provider<PopularRepository>(
  (ref) => FirestorePopularRepository(ref.watch(firestoreProvider)),
);

/// 많이 찜한 순 상위 [popularShown]개 (그사이 끝난 행사는 뺌).
/// 받기에 성공하면 [popularRefresh] 동안 기억해 검색 화면을 다시 열어도 읽지 않고,
/// 실패하면 기억하지 않아 다음에 열 때 다시 받습니다.
final popularEventsProvider = FutureProvider.autoDispose<IList<EventSummary>>((
  ref,
) async {
  final today = ref.watch(todayProvider);
  final all = await ref.watch(popularRepositoryProvider).fetch();
  final link = ref.keepAlive();
  final timer = Timer(popularRefresh, link.close);
  ref.onDispose(timer.cancel);
  return all
      .where((e) => !e.endDate.isBefore(today))
      .take(popularShown)
      .toIList();
});
