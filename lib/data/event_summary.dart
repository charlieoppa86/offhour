import 'package:flutter/foundation.dart';

import '../core/seoul_time.dart';

enum EventCategory {
  exhibition('전시'),
  popup('팝업'),

  /// 소비자용 박람회 (2026-12-16 추가). 일러스트페어·리빙디자인페어처럼 누구나 표를 사서 들어가는 행사만.
  /// 기업용(B2B) 산업 전시는 넣지 않습니다.
  fair('박람회');

  const EventCategory(this.label);
  final String label;

  /// 모르는 값은 팝업으로 (예전 앱이 새 종류를 받아도 깨지지 않게 서버는 정해진 값만 씀)
  static EventCategory parse(String? v) => switch (v) {
    'exhibition' => EventCategory.exhibition,
    'fair' => EventCategory.fair,
    _ => EventCategory.popup,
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
  });

  factory EventSummary.fromMap(Map<String, dynamic> m) => EventSummary(
    id: m['id'] as String,
    title: m['title'] as String? ?? '',
    category: EventCategory.parse(m['category'] as String?),
    region: m['region'] as String? ?? '',
    startDate: SeoulTime.parseYmd(m['startDate'] as String),
    endDate: SeoulTime.parseYmd(m['endDate'] as String),
    imageUrl: m['imageUrl'] as String? ?? '',
  );

  final String id;
  final String title;
  final EventCategory category;
  final String region;

  /// UTC 자정 날짜
  final DateTime startDate;
  final DateTime endDate;
  final String imageUrl;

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
      other.imageUrl == imageUrl;

  @override
  int get hashCode =>
      Object.hash(id, title, category, region, startDate, endDate, imageUrl);
}
