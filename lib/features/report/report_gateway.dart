import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/local_keys.dart';
import '../../core/providers.dart';
import '../../core/seoul_time.dart';

/// C-02 신고 사유 (db.md 2-6 `reason`)
enum ReportReason {
  period('기간이 달라요'),
  place('장소가 달라요'),
  hours('운영 시간이 달라요'),
  ended('이미 끝났어요'),
  other('기타');

  const ReportReason(this.label);
  final String label;
}

enum ReportResult { created, duplicate, failed }

/// 서울 날짜 "yyyymmdd" (신고 문서 ID·LS-08 기준)
String reportDay(DateTime today) =>
    SeoulTime.formatYmd(today).replaceAll('-', '');

/// API-006 정보 오류 신고. 위젯은 이것만 부르고 테스트는 가짜로 바꿉니다.
abstract interface class ReportGateway {
  Future<ReportResult> submit({
    required String eventId,
    required ReportReason reason,
    String? memo,
  });
}

class FirestoreReportGateway implements ReportGateway {
  FirestoreReportGateway(this._ref);
  final Ref _ref;

  /// 오프라인이면 Firestore 쓰기가 끝나지 않으므로 이 시간이 지나면 실패로 봅니다.
  static const timeout = Duration(seconds: 10);

  @override
  Future<ReportResult> submit({
    required String eventId,
    required ReportReason reason,
    String? memo,
  }) async {
    final uid = _ref.read(uidProvider).value;
    if (uid == null) return ReportResult.failed;
    final day = reportDay(_ref.read(todayProvider));
    try {
      // 문서 ID 규칙 덕분에 같은 날 두 번째 신고는 "수정"이 되어 보안 규칙이 거부합니다.
      await _ref
          .read(firestoreProvider)
          .doc('reports/${eventId}_${uid}_$day')
          .set({
            'eventId': eventId,
            'uid': uid,
            'reason': reason.name,
            if (memo != null && memo.isNotEmpty) 'memo': memo,
            'day': day,
            'status': 'open',
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(timeout);
      return ReportResult.created;
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied'
          ? ReportResult.duplicate
          : ReportResult.failed;
    } on TimeoutException {
      return ReportResult.failed;
    }
  }
}

final reportGatewayProvider = Provider<ReportGateway>(
  FirestoreReportGateway.new,
);

/// LS-08 오늘 신고한 행사 기록 ("{eventId}_{yyyymmdd}"). 지난 날짜는 쓸 때 지웁니다.
class ReportLog {
  const ReportLog(this._prefs);
  final SharedPreferences _prefs;

  bool contains(String eventId, DateTime today) =>
      (_prefs.getStringList(LocalKeys.reportLog) ?? const []).contains(
        '${eventId}_${reportDay(today)}',
      );

  Future<void> add(String eventId, DateTime today) {
    final day = reportDay(today);
    final kept = (_prefs.getStringList(LocalKeys.reportLog) ?? const []).where(
      (e) => e.endsWith('_$day'),
    );
    return _prefs.setStringList(LocalKeys.reportLog, [
      ...kept,
      '${eventId}_$day',
    ]);
  }
}

final reportLogProvider = Provider<ReportLog>(
  (ref) => ReportLog(ref.watch(sharedPreferencesProvider)),
);
