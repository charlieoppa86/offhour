import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// 모든 날짜 계산은 Asia/Seoul 기준 (prd.md 0-3 공통 규칙).
abstract final class SeoulTime {
  static late final tz.Location location;

  static void init() {
    tzdata.initializeTimeZones();
    location = tz.getLocation('Asia/Seoul');
  }

  static tz.TZDateTime now() => tz.TZDateTime.now(location);

  /// 서울 기준 오늘 (시각 없음).
  static DateTime today() {
    final n = now();
    return DateTime(n.year, n.month, n.day);
  }

  /// 종료일까지 남은 일수. 0이면 "오늘 종료".
  static int daysUntil(DateTime endDate) {
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    return end.difference(today()).inDays;
  }

  /// 곧 종료: 진행 중이면서 D-7 이하.
  static bool isEndingSoon(DateTime startDate, DateTime endDate) {
    final t = today();
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final d = daysUntil(endDate);
    return !start.isAfter(t) && d >= 0 && d <= 7;
  }
}
