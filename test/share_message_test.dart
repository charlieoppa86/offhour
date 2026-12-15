import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/data/event_detail.dart';
import 'package:offhour/features/event_detail/external_actions.dart';

import 'helpers.dart';

void main() {
  EventDetail detail(String start, String end) => EventDetail(
    summary: ev('long', start, end),
    address: '서울 용산구 서빙고로 137',
    sourceName: '한국문화정보원',
  );

  test('공유 문구: 같은 해면 월.일, 해를 넘기면 연도까지 (공유 페이지와 같은 규칙)', () {
    expect(
      shareMessage(detail('2026-12-01', '2026-12-20')),
      contains('📅 12.1 ~ 12.20'),
    );
    expect(
      shareMessage(detail('2023-06-15', '2027-05-30')),
      allOf(
        contains('📅 2023.6.15 ~ 2027.5.30'),
        contains('https://offhour-2026.web.app/e/long'),
      ),
    );
  });
}
