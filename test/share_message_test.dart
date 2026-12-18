import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/data/event_detail.dart';
import 'package:offhour/features/event_detail/external_actions.dart';
import 'package:offhour/l10n/app_localizations.dart';

import 'helpers.dart';

void main() {
  final ko = lookupAppLocalizations(const Locale('ko'));
  final en = lookupAppLocalizations(const Locale('en'));
  EventDetail detail(String start, String end) => EventDetail(
    summary: ev('long', start, end),
    address: '서울 용산구 서빙고로 137',
    sourceName: '한국문화정보원',
  );

  test('공유 문구: 같은 해면 월.일, 해를 넘기면 연도까지 (공유 페이지와 같은 규칙)', () {
    expect(
      shareMessage(ko, detail('2026-12-01', '2026-12-20')),
      contains('📅 12.1 ~ 12.20'),
    );
    expect(
      shareMessage(ko, detail('2023-06-15', '2027-05-30')),
      allOf(
        contains('📅 2023.6.15 ~ 2027.5.30'),
        contains('https://offhour-2026.web.app/e/long'),
      ),
    );
  });

  test('공유 문구는 보내는 사람의 앱 언어로 (영어)', () {
    final text = shareMessage(en, detail('2026-12-01', '2026-12-20'));
    expect(text, startsWith('[OFFHOUR] 행사 long'));
    expect(text, contains('Details 👉 https://offhour-2026.web.app/en/e/long'));
  });
}
