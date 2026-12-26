import 'package:material_ui/material_ui.dart';

// DESIGN.md 13-2절 그대로. 바꿀 때는 문서도 함께 고칩니다.

/// 1-1 기본 팔레트
abstract final class OffhourPalette {
  static const lime500 = Color(0xFFD4FF3A);
  static const lime600 = Color(0xFFB8E02A);
  static const coral500 = Color(0xFFFF6B4A);

  /// 카테고리 카드 전용 (2026-12-26): 전시 시안 · 박람회 핑크. 팝업은 lime500 (DESIGN.md 1-4 예외)
  static const cyan500 = Color(0xFF3ADBFF);
  static const pink500 = Color(0xFFFF4FC3);
  static const rose500 = Color(0xFFFF4D6D);
  static const ink950 = Color(0xFF0F0F12);
  static const ink900 = Color(0xFF1C1C22);
  static const ink850 = Color(0xFF24242B);
  static const ink800 = Color(0xFF2C2C34);
  static const ink700 = Color(0xFF2E2E36);
  static const ink600 = Color(0xFF44444F);
  static const gray500 = Color(0xFF52525B);
  static const gray400 = Color(0xFF8B8B94);
  static const gray300 = Color(0xFFA1A1AA);
  static const gray50 = Color(0xFFF5F5F7);
}

/// Material ColorScheme에 없는 오프아워 전용 토큰 (1-2)
@immutable
class OffhourColors extends ThemeExtension<OffhourColors> {
  const OffhourColors({
    required this.surface2,
    required this.surface3,
    required this.borderStrong,
    required this.text2,
    required this.text3,
    required this.textDisabled,
    required this.primaryPressed,
    required this.urgent,
    required this.onUrgent,
    required this.adSurface,
  });

  final Color surface2,
      surface3,
      borderStrong,
      text2,
      text3,
      textDisabled,
      primaryPressed,
      urgent,
      onUrgent,
      adSurface;

  static const dark = OffhourColors(
    surface2: OffhourPalette.ink850,
    surface3: OffhourPalette.ink800,
    borderStrong: OffhourPalette.ink600,
    text2: OffhourPalette.gray300,
    text3: OffhourPalette.gray400,
    textDisabled: OffhourPalette.gray500,
    primaryPressed: OffhourPalette.lime600,
    urgent: OffhourPalette.coral500,
    onUrgent: OffhourPalette.ink950,
    adSurface: OffhourPalette.ink850,
  );

  @override
  OffhourColors copyWith() => this;

  @override
  OffhourColors lerp(ThemeExtension<OffhourColors>? other, double t) => this;
}

/// 사용 예: context.colors.urgent
extension OffhourThemeX on BuildContext {
  OffhourColors get colors => Theme.of(this).extension<OffhourColors>()!;
}

ThemeData buildOffhourDarkTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: OffhourPalette.lime500,
    onPrimary: OffhourPalette.ink950,
    secondary: OffhourPalette.coral500,
    onSecondary: OffhourPalette.ink950,
    error: OffhourPalette.rose500,
    onError: OffhourPalette.ink950,
    surface: OffhourPalette.ink950, // bg
    onSurface: OffhourPalette.gray50, // text1
    onSurfaceVariant: OffhourPalette.gray300, // text2
    surfaceContainerLow: OffhourPalette.ink900, // surface1
    surfaceContainer: OffhourPalette.ink900,
    surfaceContainerHigh: OffhourPalette.ink850, // surface2
    surfaceContainerHighest: OffhourPalette.ink800, // surface3
    outline: OffhourPalette.ink600, // borderStrong
    outlineVariant: OffhourPalette.ink700, // border
    surfaceTint: Colors.transparent,
  );

  const tabular = [FontFeature.tabularFigures()];

  final textTheme =
      const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 28,
          height: 36 / 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ), // display
        headlineSmall: TextStyle(
          fontSize: 22,
          height: 30 / 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ), // titleLg
        titleLarge: TextStyle(
          fontSize: 18,
          height: 26 / 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ), // titleMd
        titleMedium: TextStyle(
          fontSize: 16,
          height: 24 / 16,
          fontWeight: FontWeight.w600,
        ), // titleSm
        bodyLarge: TextStyle(
          fontSize: 15,
          height: 22 / 15,
          fontWeight: FontWeight.w400,
        ), // bodyMd
        bodyMedium: TextStyle(
          fontSize: 13,
          height: 20 / 13,
          fontWeight: FontWeight.w400,
        ), // bodySm
        labelLarge: TextStyle(
          fontSize: 14,
          height: 20 / 14,
          fontWeight: FontWeight.w600,
        ), // labelMd
        labelMedium: TextStyle(
          fontSize: 12,
          height: 16 / 12,
          fontWeight: FontWeight.w600,
          fontFeatures: tabular,
        ), // labelSm
        labelSmall: TextStyle(
          fontSize: 11,
          height: 14 / 11,
          fontWeight: FontWeight.w500,
          fontFeatures: tabular,
        ), // caption
      ).apply(
        fontFamily: 'OffhourSans',
        bodyColor: OffhourPalette.gray50,
        displayColor: OffhourPalette.gray50,
      );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: OffhourPalette.ink950,
    fontFamily: 'OffhourSans',
    textTheme: textTheme,
    extensions: const [OffhourColors.dark],
    appBarTheme: const AppBarTheme(
      backgroundColor: OffhourPalette.ink950,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: textTheme.labelLarge,
        disabledBackgroundColor: OffhourPalette.ink850,
        disabledForegroundColor: OffhourPalette.gray500,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        foregroundColor: OffhourPalette.gray50,
        side: const BorderSide(color: OffhourPalette.ink600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: OffhourPalette.ink900,
      selectedColor: OffhourPalette.lime500,
      // 선택된 칩은 연두 바탕 → 검은 글자 (2026-12-26: 회색 글자가 잘 안 읽혔음)
      // 칩은 글자색을 상태별 색으로 풂 (WidgetStateColor)
      labelStyle: textTheme.labelLarge?.copyWith(
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? OffhourPalette.ink950
              : OffhourPalette.gray300,
        ),
      ),
      secondaryLabelStyle: textTheme.labelLarge?.copyWith(
        color: OffhourPalette.ink950,
      ),
      side: const BorderSide(color: OffhourPalette.ink700),
      shape: const StadiumBorder(),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      backgroundColor: OffhourPalette.ink950,
      indicatorColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? OffhourPalette.lime500
              : OffhourPalette.gray400,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => textTheme.labelMedium?.copyWith(
          color: s.contains(WidgetState.selected)
              ? OffhourPalette.gray50
              : OffhourPalette.gray400,
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: OffhourPalette.ink900,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: OffhourPalette.ink600,
      dragHandleSize: Size(36, 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: OffhourPalette.ink800,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: OffhourPalette.ink800,
      // DESIGN 8-7: 글자 bodyMd text1. 지정하지 않으면 Material 기본값(onInverseSurface =
      // 화면 배경색)이 쓰여 어두운 토스트 위에 검은 글자가 됨
      contentTextStyle: textTheme.bodyLarge?.copyWith(
        color: OffhourPalette.gray50,
      ),
      actionTextColor: OffhourPalette.lime500,
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: OffhourPalette.ink700,
      thickness: 1,
      space: 1,
    ),
  );
}
