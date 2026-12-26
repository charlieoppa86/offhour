/// 지역 12개 (db.md 7절, 여의도 2026-12-26 추가). 원본은 저장소 루트 shared/regions.json — 바꿀 때 함께 고칩니다.
/// 앱 시작 속도를 위해 JSON 파일을 읽지 않고 상수로 둡니다.
abstract final class Regions {
  static const names = <String, String>{
    'seongsu': '성수',
    'yongsan': '용산',
    'hongdae': '홍대',
    'hapjeong': '합정',
    'yeouido': '여의도',
    'songpa': '송파',
    'jongno': '종로',
    'euljiro': '을지로',
    'apgujeong': '압구정',
    'sinsa': '신사',
    'samseong': '삼성',
    'gangnam': '강남',
  };

  /// 한국어 지역 이름 (화면에는 l10n/labels.dart의 regionName·regionsSummary를 씀.
  /// 외국어 화면에서 현지 표기를 함께 보여 줄 때 이 이름을 씀)
  static String name(String code) => names[code] ?? code;
}
