import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import 'event_summary.dart';

/// API-001 월 묶음 calendars/{yyyy-mm} (db.md 2-2).
///
/// 달마다 따로 구독합니다(family). 화면에서 그 달을 더 이상 보지 않으면
/// Riverpod이 구독을 멈추고, Firestore 휴대폰 캐시가 다음 진입을 빠르게 합니다.
/// 결과는 값 비교 리스트(IList)라, 서버 문서가 바뀌어도 내용이 같으면 알림이 가지 않습니다.
final calendarMonthProvider =
    StreamProvider.family<IList<EventSummary>, String>((ref, month) {
      return ref
          .watch(firestoreProvider)
          .doc('calendars/$month')
          .snapshots()
          .map((snap) {
            // 문서 없음 → 그 달 0건 (api.md API-001)
            final items = (snap.data()?['items'] as List?) ?? const [];
            return items
                .map(
                  (e) =>
                      EventSummary.fromMap(Map<String, dynamic>.from(e as Map)),
                )
                .toIList();
          });
    });
