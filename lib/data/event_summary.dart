import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/foundation.dart';

import '../core/seoul_time.dart';

/// 화면 이름은 l10n/labels.dart (다국어).
enum EventCategory {
  exhibition,
  popup,

  /// 소비자용 박람회 (2026-12-16 추가). 일러스트페어·리빙디자인페어처럼 누구나 표를 사서 들어가는 행사만.
  /// 기업용(B2B) 산업 전시는 넣지 않습니다.
  fair;

  /// 모르는 값은 팝업으로 (예전 앱이 새 종류를 받아도 깨지지 않게 서버는 정해진 값만 씀)
  static EventCategory parse(String? v) => switch (v) {
    'exhibition' => EventCategory.exhibition,
    'fair' => EventCategory.fair,
    _ => EventCategory.popup,
  };
}

/// 입장 방식 (2026-12-18, db.md 2-1 `entry`). 모르면 null.
enum EntryType {
  walkIn,
  reservation,
  reservationPreferred;

  /// 예약 없이 들어갈 수 있는지 (필터 "예약 없이")
  bool get allowsWalkIn => this != EntryType.reservation;

  static EntryType? parse(Object? v) => switch (v) {
    'walk_in' => EntryType.walkIn,
    'reservation' => EntryType.reservation,
    'reservation_preferred' => EntryType.reservationPreferred,
    _ => null,
  };
}

/// 입장료 (2026-12-18, db.md 2-1 `admission`). 모르면 null.
enum Admission {
  free,
  paid;

  static Admission? parse(Object? v) => switch (v) {
    'free' => Admission.free,
    'paid' => Admission.paid,
    _ => null,
  };
}

/// 월 묶음 calendars/{yyyy-mm}.items 의 행사 요약 (db.md 2-2).
///
/// 불변 + 값 비교(==)라서, 내용이 같으면 Riverpod이 알림을 보내지 않고
/// 위젯도 다시 그려지지 않습니다 (docs/architecture.md 2절).
@immutable
class EventSummary {
  const EventSummary({
    required this.id,
    required this.title,
    required this.category,
    required this.region,
    required this.startDate,
    required this.endDate,
    this.imageUrl = '',
    this.entry,
    this.admission,
    this.titles = const IMapConst({}),
    this.genres = const ISetConst({}),
  });

  /// i18n → 언어별 제목. 월 묶음은 {en: "제목"}, 행사 문서는 {en: {title, openingHours}} 모양 (다국어 2단계)
  static IMap<String, String> parseTitles(Object? i18n) => switch (i18n) {
    final Map<dynamic, dynamic> m => {
      for (final MapEntry(:key, :value) in m.entries)
        if (key is String)
          if (value is String && value.isNotEmpty)
            key: value
          else if (value is Map &&
              value['title'] is String &&
              (value['title'] as String).isNotEmpty)
            key: value['title'] as String,
    }.lock,
    _ => const IMapConst({}),
  };

  factory EventSummary.fromMap(Map<String, dynamic> m) => EventSummary(
    id: m['id'] as String,
    title: m['title'] as String? ?? '',
    category: EventCategory.parse(m['category'] as String?),
    region: m['region'] as String? ?? '',
    startDate: SeoulTime.parseYmd(m['startDate'] as String),
    endDate: SeoulTime.parseYmd(m['endDate'] as String),
    imageUrl: m['imageUrl'] as String? ?? '',
    entry: EntryType.parse(m['entry']),
    admission: Admission.parse(m['admission']),
    titles: parseTitles(m['i18n']),
    genres: switch (m['genres']) {
      final List<dynamic> l => l.whereType<String>().toISet(),
      _ => const ISetConst({}),
    },
  );

  final String id;
  final String title;
  final EventCategory category;
  final String region;

  /// UTC 자정 날짜
  final DateTime startDate;
  final DateTime endDate;
  final String imageUrl;

  /// 언어별 제목 (기계 번역 + 관리자 검수, 다국어 2단계). 키는 앱 언어 이름(en·ja·zh·zh_Hant)
  final IMap<String, String> titles;

  /// 앱 언어로 보여 줄 제목. 번역이 없거나 한국어면 원문 [title]
  String titleFor(String localeName) => titles[localeName] ?? title;

  /// 관심 분류 (홈 칩, 2026-12-26). 코드는 종류마다 다름 (data/event_genres.dart). 없으면 "전체"에서만 보임
  final ISet<String> genres;

  /// 입장 방식·입장료 (모르면 null)
  final EntryType? entry;
  final Admission? admission;

  /// 새로 열린 행사로 보는 기간: 시작일 포함 [newDays]일 (오늘 시작 ~ 2일 전 시작)
  static const newDays = 3;

  /// [today]에 "NEW"인지: 시작했고, 시작한 지 [newDays]일 안이며, 아직 안 끝남
  bool isNewOn(DateTime today) {
    final since = today.difference(startDate).inDays;
    return since >= 0 && since < newDays && !endDate.isBefore(today);
  }

  /// 그날 운영 중인지 (startDate ≤ day ≤ endDate)
  bool isOpenOn(DateTime day) =>
      !day.isBefore(startDate) && !day.isAfter(endDate);

  /// 상설 전시로 보는 기간 (이만큼 이상 이어지는 전시)
  static const permanentMinDays = 365;

  /// 상설 전시: 제목에 "상설"이 있거나 1년 이상 이어지는 전시.
  /// 박물관 상설전처럼 언제 가도 되는 전시라서 모든 목록에서 맨 아래로 보냅니다.
  bool get isPermanent =>
      category == EventCategory.exhibition &&
      (title.contains('상설') ||
          endDate.difference(startDate).inDays >= permanentMinDays);

  /// 정렬 첫 기준: 상설이 아닌 행사 먼저. 같으면 0이라 다음 기준으로 넘어갑니다.
  static int permanentLast(EventSummary a, EventSummary b) =>
      (a.isPermanent ? 1 : 0) - (b.isPermanent ? 1 : 0);

  /// [from]~[to] 중 하루라도 운영하는지
  bool overlaps(DateTime from, DateTime to) =>
      !endDate.isBefore(from) && !startDate.isAfter(to);

  @override
  bool operator ==(Object other) =>
      other is EventSummary &&
      other.id == id &&
      other.title == title &&
      other.category == category &&
      other.region == region &&
      other.startDate == startDate &&
      other.endDate == endDate &&
      other.imageUrl == imageUrl &&
      other.entry == entry &&
      other.admission == admission &&
      other.titles == titles &&
      other.genres == genres;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    category,
    region,
    startDate,
    endDate,
    imageUrl,
    entry,
    admission,
    titles,
    genres,
  );
}
