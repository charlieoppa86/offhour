import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/offhour_theme.dart';

/// CMP-04 에러 · CMP-05 빈 상태 (DESIGN 8-8).
/// 가운데 정렬, 위아래 40: 아이콘 48 text3 → 제목 titleSm → 설명 bodyMd text2 → 버튼.
class StatusView extends StatelessWidget {
  const StatusView({
    super.key,
    required this.title,
    this.icon,
    this.body,
    this.actionLabel,
    this.onAction,
  });

  /// CMP-04: 네트워크 오류 + 다시 시도
  const StatusView.error({super.key, required VoidCallback onRetry})
    : title = '인터넷 연결을 확인해 주세요',
      icon = Symbols.wifi_off,
      body = '연결되면 다시 시도해 주세요',
      actionLabel = '다시 시도',
      onAction = onRetry;

  final String title;
  final IconData? icon;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 48, color: colors.text3),
            const SizedBox(height: 12),
          ],
          Text(title, textAlign: TextAlign.center, style: textTheme.titleSmall),
          if (body != null) ...[
            const SizedBox(height: 4),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: colors.text2),
            ),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
