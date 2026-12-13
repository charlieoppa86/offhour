import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';

/// 찜한 행사 중 알림 계산에 필요한 값 (users/{uid}/saves 문서의 요약).
@immutable
class SavedEnding {
  const SavedEnding({
    required this.eventId,
    required this.title,
    required this.endDate,
  });

  final String eventId;
  final String title;

  /// 종료일 (UTC 자정 = 서울 날짜)
  final DateTime endDate;

  @override
  bool operator ==(Object other) =>
      other is SavedEnding &&
      other.eventId == eventId &&
      other.title == title &&
      other.endDate == endDate;

  @override
  int get hashCode => Object.hash(eventId, title, endDate);
}

/// 예약할 종료 알림 하나 (NOTI-01).
@immutable
class EndingReminder {
  const EndingReminder({
    required this.id,
    required this.eventId,
    required this.title,
    required this.body,
    required this.at,
  });

  /// 알림 ID (행사 ID에서 만든 정수)
  final int id;
  final String eventId;
  final String title;
  final String body;

  /// 울릴 시각 (UTC)
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is EndingReminder &&
      other.id == id &&
      other.eventId == eventId &&
      other.title == title &&
      other.body == body &&
      other.at == at;

  @override
  int get hashCode => Object.hash(id, eventId, title, body, at);
}

/// 행사 ID → 알림 ID. 앱을 다시 켜도 같은 값이 나오도록 FNV-1a(32비트)를
/// 양수 31비트로 줄여 씁니다 (Android 알림 ID는 int32).
int reminderIdFor(String eventId) {
  var hash = 0x811c9dc5;
  for (final unit in eventId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

/// iOS는 앱당 예약 알림을 64개까지만 보관합니다. 여유를 두고 가까운 순으로 60개.
const maxScheduledReminders = 60;

/// 찜 목록 → 예약할 알림 (NOTI-01, prd.md 0-2).
/// 종료일 3일 전 **서울 오전 10:00**(= UTC 01:00)에 1건. 이미 지난 시각은 뺍니다.
IList<EndingReminder> endingReminders(
  Iterable<SavedEnding> saved, {
  required DateTime now,
}) {
  final list = <EndingReminder>[
    for (final s in saved)
      if (DateTime.utc(s.endDate.year, s.endDate.month, s.endDate.day - 3, 1)
          case final at when at.isAfter(now))
        EndingReminder(
          id: reminderIdFor(s.eventId),
          eventId: s.eventId,
          title: s.title,
          body: '3일 뒤 끝나요. 놓치기 전에 다녀오세요',
          at: at,
        ),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return list.take(maxScheduledReminders).toIList();
}
