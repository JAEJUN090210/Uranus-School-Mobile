import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Flutter의 기본 부품을 쓰는 곳에도 같은 색과 글자를 쓴다.
ThemeData uranusTheme() => ThemeData(
  colorScheme: const ColorScheme.light(
    primary: Palette.fgBrand,
    onPrimary: Palette.white,
    secondary: Palette.inverted,
    error: Palette.critical,
    surface: Palette.layer,
    onSurface: Palette.fgNeutral,
  ),
  scaffoldBackgroundColor: Palette.layer,
  splashFactory: NoSplash.splashFactory,
  textTheme: TextTheme(bodyMedium: Fonts.t5, bodyLarge: Fonts.t5),
  textSelectionTheme: const TextSelectionThemeData(
    cursorColor: Palette.fgBrand,
    selectionColor: Color(0x5540E0D0),
    selectionHandleColor: Palette.fgBrand,
  ),
  snackBarTheme: SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Palette.inverted,
    elevation: 0,
    insetPadding: const EdgeInsets.all(8),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    contentTextStyle: Fonts.t4Medium.tint(Palette.white),
  ),
);

/// 행동의 결과를 화면 아래에 잠깐 알려준다.
void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
}
