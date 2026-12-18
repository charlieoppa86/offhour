import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_links.dart';
import '../../data/event_detail.dart';
import '../../l10n/l10n.dart';

/// 앱 밖으로 나가는 동작(지도·브라우저·공유창)을 감쌉니다.
/// 위젯은 이것만 부르고, 테스트는 가짜로 바꿔 무엇을 열었는지 확인합니다 (architecture.md 2-10).
abstract interface class ExternalActions {
  /// 앱 또는 브라우저로 엽니다. 열 앱이 없으면 false.
  Future<bool> open(Uri uri);

  /// 앱 안 브라우저(iOS SFSafariViewController, 안드로이드 Custom Tabs)로 엽니다. 실패하면 false.
  Future<bool> openInApp(Uri uri);

  /// 휴대폰 공유 창. [origin]: iPad에서 공유 창이 붙을 버튼 위치.
  Future<void> share(String text, {Rect? origin});
}

class DeviceExternalActions implements ExternalActions {
  const DeviceExternalActions();

  @override
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> openInApp(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> share(String text, {Rect? origin}) => SharePlus.instance.share(
    ShareParams(text: text, sharePositionOrigin: origin),
  );
}

final externalActionsProvider = Provider<ExternalActions>(
  (_) => const DeviceExternalActions(),
);

/// C-11 길찾기 선택지. 앱 주소가 없거나 앱이 없으면 웹 주소로 엽니다 (UC-05).
/// 화면 이름은 [label] (다국어).
enum MapApp {
  naver,
  kakao,
  apple,
  google;

  String label(AppLocalizations l) => switch (this) {
    MapApp.naver => l.mapNaver,
    MapApp.kakao => l.mapKakao,
    MapApp.apple => l.mapApple,
    MapApp.google => l.mapGoogle,
  };

  /// iOS는 Apple 지도, 안드로이드는 Google 지도를 함께 보여 줍니다.
  /// 외국어 사용자([korean]=false)는 익숙한 Google 지도(·Apple 지도)를 먼저, 네이버·카카오는 뒤에 (다국어 3단계, 2026-12-18)
  static List<MapApp> forPlatform(
    TargetPlatform platform, {
    bool korean = true,
  }) {
    final ios =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    if (korean) return [naver, kakao, ios ? apple : google];
    return [google, if (ios) apple, naver, kakao];
  }

  /// 앱으로 바로 여는 주소 (없으면 null → 웹 주소만)
  Uri? appUri(String query) => switch (this) {
    naver => Uri.parse(
      'nmap://search?query=${Uri.encodeComponent(query)}&appname=app.offhour',
    ),
    kakao => Uri.parse('kakaomap://search?q=${Uri.encodeComponent(query)}'),
    apple || google => null,
  };

  /// 앱이 없을 때 여는 웹 주소. Apple·Google 지도는 이 주소로 앱이 열립니다.
  Uri webUri(String query) {
    final q = Uri.encodeComponent(query);
    return Uri.parse(switch (this) {
      naver => 'https://map.naver.com/p/search/$q',
      kakao => 'https://map.kakao.com/link/search/$q',
      apple => 'https://maps.apple.com/?q=$q',
      google => 'https://www.google.com/maps/search/?api=1&query=$q',
    });
  }
}

/// 지도 앱에서 행사 주소를 검색합니다. 앱이 없으면 그 지도의 웹사이트로.
Future<void> openMap(
  ExternalActions actions,
  MapApp app,
  String address,
) async {
  final appUri = app.appUri(address);
  if (appUri != null && await actions.open(appUri)) return;
  await actions.open(app.webUri(address));
}

/// 공유 메시지 (SCR-014 카피 덱). 받는 사람이 앱 없이도 이해하도록 정보 + 웹 링크. 보내는 사람의 앱 언어로.
String shareMessage(AppLocalizations l, EventDetail d) {
  // 해를 넘기는 장기 전시는 연도를 붙임 (공유 페이지 period()와 같은 규칙)
  final years = d.summary.startDate.year != d.summary.endDate.year;
  String md(DateTime x) => '${years ? '${x.year}.' : ''}${x.month}.${x.day}';
  final e = d.summary;
  return [
    l.shareHeader(e.titleFor(l.localeName)),
    '📅 ${md(e.startDate)} ~ ${md(e.endDate)}',
    if (d.address.isNotEmpty) '📍 ${d.address}',
    '',
    l.shareMore(AppLinks.eventShare(e.id, localeName: l.localeName).toString()),
  ].join('\n');
}
