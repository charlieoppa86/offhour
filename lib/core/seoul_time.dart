/// 모든 날짜 계산은 Asia/Seoul 기준 (prd.md 0-3 공통 규칙).
///
/// 서울은 1988년 이후 일광절약시간이 없는 UTC+9 고정이라, 시작 속도를 위해
/// timezone 데이터베이스를 읽지 않고 UTC에 9시간을 더해 계산합니다.
/// (로컬 알림 예약 때만 timezone 패키지를 그때 초기화합니다.)
abstract final class SeoulTime {
  static const offset = Duration(hours: 9);

  /// 테스트에서 시각을 고정할 때 씁니다.
  static DateTime Function() clock = DateTime.now;

  /// 날짜만 다루는 값은 모두 **UTC 자정 DateTime**으로 둡니다.
  /// 기기 시간대의 일광절약시간 때문에 날짜 차이가 하루 어긋나는 일을 막기 위해서입니다.

  /// 서울 벽시계 시각 (UTC DateTime에 서울 시각을 담음).
  static DateTime now() => clock().toUtc().add(offset);

  /// 서울 기준 오늘 (UTC 자정).
  static DateTime today() {
    final n = now();
    return DateTime.utc(n.year, n.month, n.day);
  }

  /// 다음 서울 자정까지 남은 시간 (오늘 값 갱신용).
  static Duration untilMidnight() =>
      today().add(const Duration(days: 1)).difference(now());

  /// "YYYY-MM-DD" → 날짜 (UTC 자정).
  static DateTime parseYmd(String ymd) {
    final p = ymd.split('-');
    return DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  /// 날짜 → "YYYY-MM-DD".
  static String formatYmd(DateTime d) =>
      '${monthKey(d)}-${d.day.toString().padLeft(2, '0')}';

  /// 날짜 → "YYYY-MM".
  static String monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  /// 종료일까지 남은 일수. 0이면 "오늘 종료".
  static int daysUntil(DateTime endDate, {DateTime? today}) {
    final t = today ?? SeoulTime.today();
    final end = DateTime.utc(endDate.year, endDate.month, endDate.day);
    return end.difference(t).inDays;
  }
}
