import 'package:go_router/go_router.dart';

/// 푸시로 받은 화면 주소를 엽니다. 행사는 지금 화면 위에, 탭 화면은 그 탭으로.
void openPushLink(GoRouter router, String link) =>
    link.startsWith('/event/') ? router.push(link) : router.go(link);
