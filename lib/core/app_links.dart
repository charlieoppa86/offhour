/// 앱 밖 주소 모음.
abstract final class AppLinks {
  /// 이용약관·개인정보 처리방침·데이터 출처 (저장소 legal/ → GitHub Pages, .github/workflows/legal-pages.yml).
  /// 원본이 하나라 문구를 고쳐도 앱 업데이트 없이 반영됩니다.
  static const legalBase = 'https://charlieoppa86.github.io/offhour';
  static final terms = Uri.parse('$legalBase/terms/');
  static final privacy = Uri.parse('$legalBase/privacy/');
  static final sources = Uri.parse('$legalBase/sources/');

  /// 문의 메일 (약관 사이트·개인정보 처리방침과 같음). 비어 있으면 앱 정보에서 "문의하기"를 숨깁니다.
  static const supportEmail = 'charlieoppa86@gmail.com';
}
