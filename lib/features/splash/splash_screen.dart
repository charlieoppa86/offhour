import 'package:material_ui/material_ui.dart';

import '../../theme/offhour_theme.dart';

/// SCR-001 스플래시. 네이티브 스플래시와 같은 `bg` 배경이라 넘어올 때 깜빡이지 않고,
/// 가운데 라임 워드마크 아래에 불러오는 중임을 보여 줍니다 (DESIGN.md 11절).
///
/// 상태를 구독하지 않습니다. 준비가 끝나면 OffhourApp이 다음 화면으로 보냅니다
/// (startupProvider → `go`, 뒤로 가기로 돌아올 수 없음).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '오프아워',
              style: textTheme.headlineLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 32),
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(height: 12),
            Text(
              '행사 정보를 불러오는 중이에요',
              style: textTheme.bodyMedium?.copyWith(color: colors.text2),
            ),
          ],
        ),
      ),
    );
  }
}
