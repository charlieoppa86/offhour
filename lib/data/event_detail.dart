import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import '../core/seoul_time.dart';
import 'event_summary.dart';

/// events/{eventId} 행사 원본 중 상세 화면에 보이는 값 (db.md 2-1, API-002).
@immutable
class EventDetail {
  const EventDetail({
    required this.summary,
    required this.address,
    required this.sourceName,
    this.brand,
    this.openingHours,
    this.officialUrl,
    this.openingHoursI18n = const {},
  });

  factory EventDetail.fromMap(String id, Map<String, dynamic> m) {
    String? opt(String key) => switch (m[key]) {
      final String v when v.trim().isNotEmpty => v.trim(),
      _ => null,
    };
    return EventDetail(
      summary: EventSummary(
        id: id,
        title: m['title'] as String? ?? '',
        category: EventCategory.parse(m['category'] as String?),
        region: m['region'] as String? ?? '',
        startDate: SeoulTime.parseYmd(m['startDate'] as String),
        endDate: SeoulTime.parseYmd(m['endDate'] as String),
        imageUrl: m['imageUrl'] as String? ?? '',
        entry: EntryType.parse(m['entry']),
        admission: Admission.parse(m['admission']),
        titles: EventSummary.parseTitles(m['i18n']),
      ),
      openingHoursI18n: {
        if (m['i18n'] case final Map<dynamic, dynamic> i18n)
          for (final MapEntry(:key, :value) in i18n.entries)
            if (key is String &&
                value is Map &&
                value['openingHours'] is String &&
                (value['openingHours'] as String).trim().isNotEmpty)
              key: (value['openingHours'] as String).trim(),
      },
      address: m['address'] as String? ?? '',
      sourceName: m['sourceName'] as String? ?? '',
      brand: opt('brand'),
      openingHours: opt('openingHours'),
      officialUrl: opt('officialUrl'),
    );
  }

  /// 목록·찜·알림이 함께 쓰는 요약 (id·이름·종류·지역·기간·이미지)
  final EventSummary summary;
  final String address;
  final String sourceName;
  final String? brand;
  final String? openingHours;
  final String? officialUrl;

  /// 언어별 운영 시간 (다국어 2단계)
  final Map<String, String> openingHoursI18n;

  /// 앱 언어로 보여 줄 운영 시간. 번역이 없으면 원문
  String? openingHoursFor(String localeName) => openingHours == null
      ? null
      : openingHoursI18n[localeName] ?? openingHours;

  @override
  bool operator ==(Object other) =>
      other is EventDetail &&
      other.summary == summary &&
      other.address == address &&
      other.sourceName == sourceName &&
      other.brand == brand &&
      other.openingHours == openingHours &&
      other.officialUrl == officialUrl &&
      mapEquals(other.openingHoursI18n, openingHoursI18n);

  @override
  int get hashCode => Object.hash(
    summary,
    address,
    sourceName,
    brand,
    openingHours,
    officialUrl,
    Object.hashAllUnordered(
      openingHoursI18n.entries.map((e) => '${e.key}=${e.value}'),
    ),
  );
}

/// API-002 행사 상세. 문서 1개를 구독합니다 (운영자가 고치면 바로 반영).
/// **null = 찾을 수 없음(404)**: 문서가 없거나, 숨김·삭제돼 보안 규칙이 읽기를 막은 경우.
final eventDetailProvider = StreamProvider.family<EventDetail?, String>((
  ref,
  eventId,
) {
  return ref
      .watch(firestoreProvider)
      .doc('events/$eventId')
      .snapshots()
      .map((s) => s.exists ? EventDetail.fromMap(s.id, s.data()!) : null)
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (error, stack, sink) {
            if (error is FirebaseException &&
                error.code == 'permission-denied') {
              sink.add(null);
            } else {
              sink.addError(error, stack);
            }
          },
        ),
      );
});
