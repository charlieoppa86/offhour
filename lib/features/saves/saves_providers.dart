import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/seoul_time.dart';
import '../../data/event_summary.dart';
import '../notifications/ending_reminders.dart';
import 'saves_sync.dart';

/// API-011 찜 목록: users/{uid}/saves 구독 1개를 앱 전체가 공유합니다.
/// Firestore는 휴대폰에 먼저 반영한 뒤 서버로 보내므로, 찜을 누르면 이 값이 즉시 바뀝니다.
final savedIdsProvider = StreamProvider<ISet<String>>((ref) {
  final uid = ref.watch(uidProvider).value;
  if (uid == null) return Stream.value(const ISetConst({}));
  return ref
      .watch(firestoreProvider)
      .collection('users/$uid/saves')
      .snapshots()
      .map((s) => s.docs.map((d) => d.id).toISet());
});

/// 내 캘린더(SCR-006)용 찜 목록 전체. 같은 쿼리라 구독은 하나로 합쳐집니다.
final savedEventsProvider = StreamProvider<IList<SavedEvent>>((ref) {
  final uid = ref.watch(uidProvider).value;
  if (uid == null) return Stream.value(const IListConst([]));
  return ref
      .watch(firestoreProvider)
      .collection('users/$uid/saves')
      .snapshots()
      .map(
        (s) => s.docs
            .where(
              (d) =>
                  d.data()['startDate'] is String &&
                  d.data()['endDate'] is String,
            )
            .map((d) => SavedEvent.fromMap(d.id, d.data()))
            .toIList(),
      );
});

/// 찜한 행사의 종료 알림용 요약 (NOTI-01). 찜 문서에 저장해 둔 제목·종료일을 씁니다.
/// 같은 쿼리라 Firestore가 savedIdsProvider와 한 구독으로 합쳐 처리합니다.
final savedEndingsProvider = StreamProvider<IList<SavedEnding>>((ref) {
  final uid = ref.watch(uidProvider).value;
  if (uid == null) return Stream.value(const IListConst([]));
  return ref
      .watch(firestoreProvider)
      .collection('users/$uid/saves')
      .snapshots()
      .map(
        (s) => s.docs
            .where((d) => d.data()['endDate'] is String)
            // 정보가 내려간 행사는 알림을 보내지 않음 (SCR-006 UC-06)
            .where((d) => d.data()['changed'] != 'removed')
            .map(
              (d) => SavedEnding(
                eventId: d.id,
                title: (d.data()['title'] as String?) ?? '찜한 행사',
                endDate: SeoulTime.parseYmd(d.data()['endDate'] as String),
                titles: EventSummary.parseTitles(d.data()['i18n']),
                startDate: switch (d.data()['startDate']) {
                  final String s => SeoulTime.parseYmd(s),
                  _ => null,
                },
              ),
            )
            .toIList(),
      );
});

/// 행사 하나의 찜 여부.
///
/// 하트 버튼은 이 값만 구독합니다. 찜 목록 전체가 바뀌어도 **이 행사의 true/false가
/// 그대로면 알림이 가지 않으므로**, 누른 행사의 하트 하나만 다시 그려집니다.
final isSavedProvider = Provider.family<bool, String>((ref, eventId) {
  return ref.watch(
    savedIdsProvider.select((ids) => ids.value?.contains(eventId) ?? false),
  );
});

final savesControllerProvider = Provider<SavesController>(SavesController.new);

class SavesController {
  SavesController(this._ref);
  final Ref _ref;

  /// 찜/해제. 바뀐 결과를 돌려주고, 로그인(익명) 전이면 null → "연결이 불안정해요" 토스트.
  /// 알림 예약은 reminderPlanProvider가 찜 목록을 보고 맞춥니다. event_save 기록은 toggleSaveWithFeedback.
  ///
  /// 쓰기는 기다리지 않습니다: Firestore 쓰기 Future는 **서버 저장이 끝나야** 끝나서,
  /// 오프라인이면 계속 기다리게 됩니다. 휴대폰 캐시에는 즉시 반영되고
  /// savedIdsProvider가 바로 바뀌므로 화면은 기다릴 필요가 없습니다 (api.md API-011 오프라인).
  SaveToggle? toggle(EventSummary e) {
    final uid = _ref.read(uidProvider).value;
    if (uid == null) return null;
    final doc = _ref.read(firestoreProvider).doc('users/$uid/saves/${e.id}');
    HapticFeedback.lightImpact();

    if (_ref.read(isSavedProvider(e.id))) {
      unawaited(doc.delete());
      return SaveToggle.removed;
    }
    unawaited(
      doc.set({
        'eventId': e.id,
        'title': e.title,
        'category': e.category.name,
        'region': e.region,
        'startDate': SeoulTime.formatYmd(e.startDate),
        'endDate': SeoulTime.formatYmd(e.endDate),
        'imageUrl': e.imageUrl,
        // 언어별 제목: 찜 알림을 앱 언어로 보내려고 (다국어 3단계)
        if (e.titles.isNotEmpty) 'i18n': e.titles.unlock,
        'savedAt': FieldValue.serverTimestamp(),
      }),
    );
    return SaveToggle.saved;
  }

  /// 찾을 수 없게 된 행사를 찜 목록에서 지웁니다 (SCR-014 404 "찜 목록에서 지우기").
  void remove(String eventId) {
    final uid = _ref.read(uidProvider).value;
    if (uid == null) return;
    unawaited(
      _ref.read(firestoreProvider).doc('users/$uid/saves/$eventId').delete(),
    );
  }
}

enum SaveToggle { saved, removed }
