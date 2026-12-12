import 'package:flutter/foundation.dart';

import '../core/seoul_time.dart';

enum EventCategory {
  exhibition('전시'),
  popup('팝업');

  const EventCategory(this.label);
  final String label;

  static EventCategory parse(String? v) =>
      v == 'exhibition' ? EventCategory.exhibition : EventCategory.popup;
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
