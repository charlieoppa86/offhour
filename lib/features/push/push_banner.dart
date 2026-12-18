import 'package:material_ui/material_ui.dart';

import 'push_message.dart';
import '../../l10n/l10n.dart';

/// 앱을 보고 있을 때 온 푸시를 앱 아래쪽 배너로 보여 줍니다 (휴대폰 알림 대신).
/// 열 화면이 있으면 "보기" 버튼.
void showPushBanner(
  ScaffoldMessengerState? messenger,
  PushMessage message, {
  VoidCallback? onOpen,
}) {
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: PushBannerContent(message: message),
        duration: const Duration(seconds: 5),
        action: onOpen == null
            ? null
            : SnackBarAction(
                label: messenger.context.l10n.view,
                onPressed: onOpen,
              ),
      ),
    );
}

class PushBannerContent extends StatelessWidget {
  const PushBannerContent({super.key, required this.message});

  final PushMessage message;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        if (message.body.isNotEmpty)
          Text(message.body, maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}
