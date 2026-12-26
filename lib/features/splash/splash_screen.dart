import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';

/// SCR-001 스플래시. 네이티브 스플래시와 같은 `bg` 배경 위에 스트리트 그래픽 배경을 펼치고,
/// 가운데에 앱 아이콘 로고, 그 아래 "최신 정보 불러오는 중..."(2026-12-26, 예전엔 한 줄 소개)과 작은 로딩 표시를 둡니다 (DESIGN.md 11절).
///
/// 상태를 구독하지 않습니다. 준비가 끝나면(최소 2.5초) OffhourApp이 다음 화면으로 보냅니다
/// (startupProvider → `go`, 뒤로 가기로 돌아올 수 없음).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  static const background = 'assets/brand/splash-bg.jpg';
  static const logo = 'assets/brand/app-icon.png';
  static const logoSize = 144.0;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 배경 그래픽: 화면을 꽉 채우고(cover), 보이는 크기로만 디코딩 (architecture.md 3-7).
          // 디코딩이 끝나면 살짝 나타나 네이티브 스플래시(단색)에서 자연스럽게 이어짐.
          Image.asset(
            background,
            fit: BoxFit.cover,
            cacheWidth: (size.width * dpr).round(),
            excludeFromSemantics: true,
            frameBuilder: (_, child, frame, syncLoaded) => syncLoaded
                ? child
                : AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: const Duration(milliseconds: 300),
                    child: child,
                  ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  label: context.l10n.appName,
                  image: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(logoSize * 0.225),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withValues(alpha: 0.25),
                          blurRadius: 32,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(logoSize * 0.225),
                      child: Image.asset(
                        logo,
                        width: logoSize,
                        height: logoSize,
                        cacheWidth: (logoSize * dpr).round(),
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // 로고 아래 불러오는 중 문구. 배경 가운데가 어두워 text1(흰색)로 대비 확보
                Text(
                  context.l10n.splashLoading,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: context.l10n.loading,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
