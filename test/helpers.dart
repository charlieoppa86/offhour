import 'dart:async';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:offhour/core/providers.dart';
import 'package:offhour/core/seoul_time.dart';
import 'package:offhour/data/calendar_repository.dart';
import 'package:offhour/data/event_summary.dart';
import 'package:offhour/features/saves/saves_providers.dart';

/// 테스트 기준일: 2026-12-16 (수)
final testToday = DateTime.utc(2026, 12, 16);

class FixedToday extends TodayNotifier {
  @override
  DateTime build() => testToday;
}

EventSummary ev(
  String id,
  String start,
  String end, {
  EventCategory category = EventCategory.popup,
  String region = 'seongsu',
}) => EventSummary(
  id: id,
  title: '행사 $id',
  category: category,
  region: region,
  startDate: SeoulTime.parseYmd(start),
  endDate: SeoulTime.parseYmd(end),
);

/// Firebase 없이 앱을 돌리기 위한 기본 override.
List<Override> fakeBackend({
  Map<String, List<EventSummary>> months = const {},
  Stream<ISet<String>>? savedIds,
}) => [
  todayProvider.overrideWith(FixedToday.new),
  uidProvider.overrideWith((ref) => Stream.value('test-uid')),
  calendarMonthProvider.overrideWith(
    (ref, month) => Stream.value((months[month] ?? const []).lock),
  ),
  savedIdsProvider.overrideWith(
    (ref) => savedIds ?? Stream.value(const ISetConst({})),
  ),
];
