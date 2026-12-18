import 'package:intl/intl.dart';

import 'app_localizations.dart';

/// 언어에 맞는 날짜 글자 (다국어, 2026-12-18). 날짜 값은 서울 기준 UTC 자정(SeoulTime).
/// 번체 중국어는 intl의 대만 형식을 씁니다.
String intlLocale(AppLocalizations l) => switch (l.localeName) {
  'zh' => 'zh_CN',
  'zh_Hant' => 'zh_TW',
  final other => other,
};

/// "12월 16일" / "Dec 16" / "12月16日"
String monthDay(AppLocalizations l, DateTime d) =>
    DateFormat.MMMd(intlLocale(l)).format(d);

/// "목" / "Thu" / "木" / "周四"
String weekdayShort(AppLocalizations l, DateTime d) =>
    DateFormat.E(intlLocale(l)).format(d);

/// "목요일" / "Thursday" (스크린리더용)
String weekdayLong(AppLocalizations l, DateTime d) =>
    DateFormat.EEEE(intlLocale(l)).format(d);

/// "12월 17일 (목)" / "Thu, Dec 17" / "12月17日(木)"
String monthDayWeekday(AppLocalizations l, DateTime d) =>
    DateFormat.MMMEd(intlLocale(l)).format(d);

/// "2026년 12월" / "December 2026" / "2026年12月"
String yearMonth(AppLocalizations l, DateTime d) =>
    DateFormat.yMMMM(intlLocale(l)).format(d);

/// 숫자 날짜 "12.19" (모든 언어 같음)
String shortMd(DateTime d) => '${d.month}.${d.day}';
