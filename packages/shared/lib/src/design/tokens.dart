import 'package:flutter/painting.dart';

/// Turquoise의 색. 이름은 PC와 웹의 --seed-color-* 와 같다.
abstract final class Palette {
  static const fgNeutral = Color(0xFF1A1C20);
  static const fgMuted = Color(0xFF555D6D);
  static const fgSubtle = Color(0xFF868B94);
  static const fgDisabled = Color(0xFFD1D3D8);
  static const fgBrand = Color(0xFF00736A);
  static const fgBrandContrast = Color(0xFF01544D);
  static const fgOnBrand = Color(0xFF032D29);
  static const fgCritical = Color(0xFFFA342C);
  static const fgCriticalContrast = Color(0xFF921708);
  static const fgWarningContrast = Color(0xFF4F3E1F);
  static const fgPositiveContrast = Color(0xFF075445);
  static const fgInformativeContrast = Color(0xFF0B4596);
  static const white = Color(0xFFFFFFFF);

  static const layer = Color(0xFFFFFFFF);
  static const basement = Color(0xFFF3F4F5);
  static const neutralWeak = Color(0xFFF3F4F5);
  static const neutralWeakPressed = Color(0xFFEEEFF1);
  static const inverted = Color(0xFF2A3038);
  static const tab = Color(0x0D14273B);
  static const brand = Color(0xFF40E0D0);
  static const brandPressed = Color(0xFF28C7B8);
  static const brandWeak = Color(0xFFEAFDFA);
  static const critical = Color(0xFFFA342C);
  static const criticalWeak = Color(0xFFFDF0F0);
  static const warningWeak = Color(0xFFFFF7DE);
  static const positiveWeak = Color(0xFFEDFAF6);
  static const informativeWeak = Color(0xFFEFF6FF);
  static const overlay = Color(0x74000000);

  static const strokeWeak = Color(0x23000F33);
  static const strokeSubtle = Color(0x0C000000);
  static const strokeBrand = Color(0xFF00736A);
}

/// 글자 모양. 이름은 PC와 웹의 글자 클래스와 같다.
abstract final class Fonts {
  static TextStyle _style(double size, double line, FontWeight weight) =>
      TextStyle(
        fontFamily: 'Pretendard',
        package: 'shared',
        fontSize: size,
        height: line / size,
        leadingDistribution: TextLeadingDistribution.even,
        fontWeight: weight,
        // 굵기가 하나로 이어진 글꼴이라 굵기를 직접 정한다.
        fontVariations: [FontVariation.weight(weight.value.toDouble())],
        letterSpacing: 0,
        color: Palette.fgNeutral,
      );

  static final badge = _style(11, 15, FontWeight.w500);
  static final badgeBold = _style(11, 15, FontWeight.w700);
  static final t3 = _style(13, 18, FontWeight.w400);
  static final t3Bold = _style(13, 18, FontWeight.w700);
  static final t4 = _style(14, 19, FontWeight.w400);
  static final t4Medium = _style(14, 19, FontWeight.w500);
  static final t4Bold = _style(14, 19, FontWeight.w700);
  static final t5 = _style(16, 22, FontWeight.w400);
  static final t5Medium = _style(16, 22, FontWeight.w500);
  static final t5Bold = _style(16, 22, FontWeight.w700);
  static final t6Bold = _style(18, 24, FontWeight.w700);
  static final t7Bold = _style(20, 27, FontWeight.w700);
  static final t8Bold = _style(22, 30, FontWeight.w700);
  static final screenTitle = _style(26, 35, FontWeight.w700);
  static final article = _style(16, 24, FontWeight.w400);
}

extension Tinted on TextStyle {
  TextStyle tint(Color color) => copyWith(color: color);
  TextStyle get muted => tint(Palette.fgMuted);
}
