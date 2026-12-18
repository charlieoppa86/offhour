import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/event_summary.dart';
import 'saves_providers.dart';

/// API-010 비교 결과 (users/{uid}/saves/{id}.changed)
enum SaveChange {
  period,
  removed;

  static SaveChange? parse(Object? v) => switch (v) {
    'period' => period,
    'removed' => removed,
    _ => null,
  };
}

/// 찜 문서 하나 (오프라인에서도 보이도록 찜할 때의 요약을 저장해 둠).
@immutable
class SavedEvent {
  const SavedEvent({required this.summary, this.change, this.syncedAt});

  factory SavedEvent.fromMap(String id, Map<String, dynamic> m) => SavedEvent(
    summary: EventSummary(
      id: id,
      title: m['title'] as String? ?? '찜한 행사',
      category: EventCategory.parse(m['category'] as String?),
      region: m['region'] as String? ?? '',
      startDate: SeoulTime.parseYmd(m['startDate'] as String),
      endDate: SeoulTime.parseYmd(m['endDate'] as String),
      imageUrl: m['imageUrl'] as String? ?? '',
      titles: EventSummary.parseTitles(m['i18n']),
    ),
    change: SaveChange.parse(m['changed']),
    syncedAt: (m['syncedAt'] as Timestamp?)?.toDate(),
  );

  final EventSummary summary;
  final SaveChange? change;

  /// 행사 원본과 마지막으로 비교한 시각. 아직 서버 시각이 안 정해졌으면 null.
  final DateTime? syncedAt;

  @override
  bool operator ==(Object other) =>
      other is SavedEvent &&
      other.summary == summary &&
      other.change == change &&
      other.syncedAt == syncedAt;

  @override
  int get hashCode => Object.hash(summary, change, syncedAt);
}

/// 마지막 비교 후 1시간이 지난 찜이 하나라도 있으면 비교합니다 (SCR-006).
const syncInterval = Duration(hours: 1);

bool needsSync(Iterable<SavedEvent> saved, {required DateTime now}) =>
    saved.any(
      (s) => s.syncedAt == null || now.difference(s.syncedAt!) >= syncInterval,
    );

/// API-010 앱 처리: 찜해 둔 요약과 행사 원본을 비교해 찜 문서에 쓸 값을 돌려줍니다.
///
/// - 원본에 없음(숨김·삭제) → `changed: removed` (알림 취소)
/// - 기간이 다름 → 새 기간 + `changed: period` (알림 재예약)
/// - 내려갔다가 다시 공개됨 → 라벨 지움
/// - 이름·이미지만 다름 → 조용히 갱신
/// 바꿀 것이 없는 찜도 빈 맵으로 돌려줘 `syncedAt`만 갱신되게 합니다.
Map<String, Map<String, Object?>> syncUpdates(
  Iterable<SavedEvent> saved,
  Map<String, EventSummary> latest,
) {
  String ymd(DateTime d) => SeoulTime.formatYmd(d);
  return {
    for (final s in saved)
      s.summary.id: switch (latest[s.summary.id]) {
        null => {if (s.change != SaveChange.removed) 'changed': 'removed'},
        final e => {
          if (e.startDate != s.summary.startDate ||
              e.endDate != s.summary.endDate) ...{
            'startDate': ymd(e.startDate),
            'endDate': ymd(e.endDate),
            'changed': 'period',
          } else if (s.change == SaveChange.removed)
            'changed': FieldValue.delete(),
          if (e.title != s.summary.title) 'title': e.title,
          if (e.imageUrl != s.summary.imageUrl) 'imageUrl': e.imageUrl,
          // 번역이 생기거나 바뀌면 함께 (찜 알림 제목, 다국어 3단계)
          if (e.titles.isNotEmpty && e.titles != s.summary.titles)
            'i18n': e.titles.unlock,
        },
      },
  };
}

/// API-010 실행. 실패해도 조용히 넘어갑니다 (저장된 목록을 그대로 보여 주고 다음 진입 때 재시도).
class SavesSync {
  SavesSync(this._ref);
  final Ref _ref;
  bool _running = false;

  /// [force]: 당겨서 새로고침 — 1시간 조건을 무시합니다.
  Future<void> run({bool force = false}) async {
    if (_running) return;
    final uid = _ref.read(uidProvider).value;
    final saved = _ref.read(savedEventsProvider).value;
    if (uid == null || saved == null || saved.isEmpty) return;
    if (!force && !needsSync(saved, now: SeoulTime.clock().toUtc())) return;

    _running = true;
    try {
      final db = _ref.read(firestoreProvider);
      final ids = saved.map((s) => s.summary.id).toList();
      // 한 건씩 읽습니다. `documentId in [...]` 조회는 보안 규칙이 문서마다 따로 검사해서,
      // 찜 중 하나라도 숨김·삭제되면 조회 전체가 거부됩니다 (에뮬레이터로 확인). 읽기 비용은 같음.
      final results = await Future.wait(ids.map((id) => _fetch(db, id)));
      final latest = {for (final e in results.nonNulls) e.id: e};

      final batch = db.batch();
      syncUpdates(saved, latest).forEach((id, fields) {
        batch.update(db.doc('users/$uid/saves/$id'), {
          ...fields,
          // 휴대폰 시각: 서버 시각은 확정 전까지 null로 읽혀, 오프라인이면 탭을 열 때마다
          // 다시 비교하게 됨. 이 값은 앱의 1시간 규칙에만 씀
          'syncedAt': Timestamp.fromDate(SeoulTime.clock().toUtc()),
        });
      });
      // 휴대폰 캐시에는 즉시 반영되므로 서버 저장 완료는 기다리지 않음
      unawaited(batch.commit().catchError((_) {}));
    } on FirebaseException {
      // 오프라인 등: 저장본 그대로 (UC-02)
    } finally {
      _running = false;
    }
  }

  /// 공개 중이면 요약, 숨김·삭제·없음(보안 규칙 거부 포함)이면 null.
  /// 그 밖의 오류(오프라인 등)는 그대로 던져 이번 비교를 통째로 건너뜁니다.
  static Future<EventSummary?> _fetch(FirebaseFirestore db, String id) async {
    try {
      final d = await db
          .doc('events/$id')
          .get(const GetOptions(source: Source.server));
      final data = d.data();
      if (data == null || data['status'] != 'published') return null;
      return EventSummary.fromMap({...data, 'id': id});
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied' || e.code == 'not-found') return null;
      rethrow;
    }
  }
}

final savesSyncProvider = Provider<SavesSync>(SavesSync.new);

/// 화면에 보일 두 구역 (C-02 가볼 곳: 종료일 가까운 순 / C-03 끝난 행사: 최근 끝난 순)
typedef MySections = ({IList<SavedEvent> upcoming, IList<SavedEvent> ended});

final mySectionsProvider = Provider<MySections?>((ref) {
  final saved = ref.watch(savedEventsProvider).value;
  if (saved == null) return null;
  final today = ref.watch(todayProvider);
  int byEnd(SavedEvent a, SavedEvent b) {
    final c = a.summary.endDate.compareTo(b.summary.endDate);
    return c != 0 ? c : a.summary.startDate.compareTo(b.summary.startDate);
  }

  // 구역마다 상설 전시는 맨 아래
  int Function(SavedEvent, SavedEvent) permanentLast(
    int Function(SavedEvent, SavedEvent) then,
  ) => (a, b) {
    final p = EventSummary.permanentLast(a.summary, b.summary);
    return p != 0 ? p : then(a, b);
  };

  final upcoming = saved.where((s) => !s.summary.endDate.isBefore(today));
  final ended = saved.where((s) => s.summary.endDate.isBefore(today));
  return (
    upcoming: upcoming.toList().sorted(permanentLast(byEnd)).lock,
    ended: ended.toList().sorted(permanentLast((a, b) => byEnd(b, a))).lock,
  );
});

extension<T> on List<T> {
  List<T> sorted(int Function(T, T) compare) => this..sort(compare);
}
