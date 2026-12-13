/// 지역 11개 (db.md 7절). 원본은 저장소 루트 shared/regions.json — 바꿀 때 함께 고칩니다.
/// 앱 시작 속도를 위해 JSON 파일을 읽지 않고 상수로 둡니다.
abstract final class Regions {
  static const names = <String, String>{
    'seongsu': '성수',
    'yongsan': '용산',
    'hongdae': '홍대',
    'hapjeong': '합정',
    'songpa': '송파',
    'jongno': '종로',
    'euljiro': '을지로',
    'apgujeong': '압구정',
    'sinsa': '신사',
    'samseong': '삼성',
    'gangnam': '강남',
  };

  static String name(String code) => names[code] ?? code;

  /// 고른 지역 요약 (SCR-003 C-04): 없음 → "전체 지역", 1곳 → "성수",
  /// 2곳 → "성수, 용산", 3곳 이상 → "성수 외 2곳". 순서는 [names] 순서로 고정.
  static String summary(Iterable<String> codes) {
    final sorted = names.keys.where(codes.contains).toList();
    return switch (sorted.length) {
      0 => '전체 지역',
      1 => names[sorted[0]]!,
      2 => '${names[sorted[0]]}, ${names[sorted[1]]}',
      _ => '${names[sorted[0]]} 외 ${sorted.length - 1}곳',
    };
  }
}
