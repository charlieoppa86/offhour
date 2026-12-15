import 'package:flutter_test/flutter_test.dart';
import 'package:offhour/theme/offhour_theme.dart';

void main() {
  test('토스트(스낵바) 글자는 흰색 text1 (DESIGN 8-7) — 어두운 바탕에 검은 글자가 되지 않게', () {
    final theme = buildOffhourDarkTheme();
    expect(theme.snackBarTheme.backgroundColor, OffhourPalette.ink800);
    expect(theme.snackBarTheme.contentTextStyle?.color, OffhourPalette.gray50);
    expect(theme.snackBarTheme.contentTextStyle?.fontSize, 15); // bodyMd
  });
}
