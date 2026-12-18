import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// 찜한 행사 중 알림 계산에 필요한 값 (users/{uid}/saves 문서의 요약).
@immutable
class SavedEnding {
  const SavedEnding({
    required this.eventId,
    required this.title,
    required this.endDate,
    this.startDate,
    this.titles = const IMapConst({}),
  });

  final String eventId;
  final String title;

  /// 종료일 (UTC 자정 = 서울 날짜)
  final DateTime endDate;

  /// 시작일 (오픈 전날 알림용, 2026-12-18). 찜 문서에 없으면 null
  final DateTime? startDate;

  /// 언어별 제목 (다국어 3단계). 없으면 [title]
  final IMap<String, String> titles;

  @override
  bool operator ==(Object other) =>
      other is SavedEnding &&
      other.eventId == eventId &&
      other.title == title &&
      other.endDate == endDate &&
      other.startDate == startDate &&
      other.titles == titles;

  @override
  int get hashCode => Object.hash(eventId, title, endDate, startDate, titles);
}

/// 예약할 알림 하나: 종료 3일 전(NOTI-01) 또는 오픈 전날(NOTI-02).
@immutable
class EndingReminder {
  const EndingReminder({
    required this.id,
    required this.eventId,
    required this.title,
    required this.body,
    required this.at,
    this.channelName,
    this.channelDescription,
  });

  /// 알림 ID (행사 ID에서 만든 정수)
  final int id;
  final String eventId;
  final String title;
  final String body;

  /// 울릴 시각 (UTC)
  final DateTime at;

  /// 안드로이드 알림 채널 이름·설명 (앱 언어)
  final String? channelName;
  final String? channelDescription;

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

/// 오픈 전날 알림의 ID: 종료 알림과 겹치지 않게 다른 열쇠로 만듭니다.
int openingReminderIdFor(String eventId) => reminderIdFor('open:$eventId');

/// 찜 목록 → 예약할 알림 (prd.md 0-2). 둘 다 **서울 오전 10:00**(= UTC 01:00)이고 이미 지난 시각은 뺍니다.
/// - NOTI-01 종료일 3일 전
/// - NOTI-02 오픈 전날 (2026-12-18, [opening]이 켜져 있고 아직 시작 전인 행사). 팝업은 첫날 오픈런·한정 굿즈가 중요해서
/// 알림 문구는 [l10n](앱 언어)로 만듭니다. 언어를 바꾸면 다시 계산되어 새 언어로 다시 예약됩니다.
IList<EndingReminder> endingReminders(
  Iterable<SavedEnding> saved, {
  required DateTime now,
  required AppLocalizations l10n,
  bool opening = true,
}) {
  final list = <EndingReminder>[
    for (final s in saved) ...[
      if (DateTime.utc(s.endDate.year, s.endDate.month, s.endDate.day - 3, 1)
          case final at when at.isAfter(now))
        EndingReminder(
          id: reminderIdFor(s.eventId),
          eventId: s.eventId,
          title: s.titles[l10n.localeName] ?? s.title,
          body: l10n.reminderEndingBody,
          at: at,
          channelName: l10n.notiChannelName,
          channelDescription: l10n.notiChannelDescription,
        ),
      if (opening && s.startDate != null)
        if (DateTime.utc(
              s.startDate!.year,
              s.startDate!.month,
              s.startDate!.day - 1,
              1,
            )
            case final at when at.isAfter(now))
          EndingReminder(
            id: openingReminderIdFor(s.eventId),
            eventId: s.eventId,
            title: s.titles[l10n.localeName] ?? s.title,
            body: l10n.reminderOpeningBody,
            at: at,
            channelName: l10n.notiChannelName,
            channelDescription: l10n.notiChannelDescription,
          ),
    ],
  ]..sort((a, b) => a.at.compareTo(b.at));
  return list.take(maxScheduledReminders).toIList();
}
