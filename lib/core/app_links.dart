/// 앱 밖 주소 모음.
abstract final class AppLinks {
  /// 이용약관·개인정보 처리방침·데이터 출처 (저장소 legal/ → GitHub Pages, .github/workflows/legal-pages.yml).
  /// 원본이 하나라 문구를 고쳐도 앱 업데이트 없이 반영됩니다.
  static const legalBase = 'https://charlieoppa86.github.io/offhour';
  static final terms = Uri.parse('$legalBase/terms/');
  static final privacy = Uri.parse('$legalBase/privacy/');
  static final sources = Uri.parse('$legalBase/sources/');

  /// 앱 언어에 맞는 법적 문서 (다국어 4단계): 한국어는 원문, 그 밖은 영문판(legal/en)
  static Uri legal(String doc, String localeName) =>
      Uri.parse('$legalBase${localeName == 'ko' ? '' : '/en'}/$doc/');

  /// 공유 페이지 WEB-01 (`/e/{행사ID}`, functions/src/web/share-page.ts `SITE.origin`과 같음).
  /// 도메인을 사서 연결하면 두 곳을 함께 바꿉니다. 이미 보낸 링크는 이 주소로 계속 열립니다.
  static const shareBase = 'https://offhour-2026.web.app';
  static Uri eventShare(String eventId, {String localeName = 'ko'}) =>
      Uri.parse(
        '$shareBase${webPrefix(localeName)}/e/${Uri.encodeComponent(eventId)}',
      );

  /// 앱 언어 → 공유 사이트 언어 주소 앞부분 (다국어 4단계, functions/src/web/web-i18n.ts와 같음).
  /// 보내는 사람의 앱 언어로 열림 (페이지 안에서 다른 언어로 바꿀 필요 없이 검색엔진은 hreflang으로 연결)
  static String webPrefix(String localeName) => switch (localeName) {
    'en' => '/en',
    'ja' => '/ja',
    'zh' => '/zh-hans',
    'zh_Hant' => '/zh-hant',
    _ => '',
  };

  /// 문의 메일 (약관 사이트·개인정보 처리방침과 같음). 비어 있으면 앱 정보에서 "문의하기"를 숨깁니다.
  static const supportEmail = 'charlieoppa86@gmail.com';
}
