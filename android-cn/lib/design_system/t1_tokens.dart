import 'package:flutter/material.dart';

/// 国内 T1 双端排版令牌。电脑端按 1440 宽，手机端按 390 宽。
class T1Tokens {
  T1Tokens._();

  static const Color textPrimary = Color(0xFF18181B);
  static const Color textSecondary = Color(0xFF52525B);
  static const Color textWeak = Color(0xFF6B6B76);
  static const Color textDisabled = Color(0xFFA1A1AA);

  static const Color success = Color(0xFF047857);
  static const Color warning = Color(0xFFB45309);
  static const Color danger = Color(0xFFB91C1C);

  static const Color page = Color(0xFFFDF9F4);
  static const Color card = Color(0xFFFFFFFF);
  static const Color inset = Color(0xFFF7F3EE);
  static const Color line = Color(0x1A18181B);
  static const Color iconWash = Color(0x14144227);

  static const double radiusCardPhone = 16;
  static const double radiusCardDesktop = 20;
  static const double radiusInset = 12;
  static const double radiusIcon = 12;

  static const double iconPhone = 40;
  static const double iconDesktop = 44;
  static const double tapMin = 44;

  static const double pagePadPhone = 16;
  static const double cardPadPhone = 16;
  static const double cardPadDesktop = 20;
  static const double cardGapPhone = 12;
  static const double cardGapDesktop = 16;
  static const double sectionPhone = 24;
  static const double sectionDesktop = 32;
  static const double paraGap = 14;
  static const double bodyMaxWidth = 680;


  static bool isDesktop(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

  static T1Type typeOf(BuildContext context) => isDesktop(context) ? T1Type.desktop : T1Type.phone;

  static double pagePad(BuildContext context) => isDesktop(context) ? 24 : pagePadPhone;

  static double cardPad(BuildContext context) => isDesktop(context) ? cardPadDesktop : cardPadPhone;

  static double cardGap(BuildContext context) => isDesktop(context) ? cardGapDesktop : cardGapPhone;

  static double sectionGap(BuildContext context) => isDesktop(context) ? sectionDesktop : sectionPhone;

  static double iconBox(BuildContext context) => isDesktop(context) ? iconDesktop : iconPhone;

  static double cardRadius(BuildContext context) => isDesktop(context) ? radiusCardDesktop : radiusCardPhone;
}

class T1Type {
  const T1Type({
    required this.heroSize,
    required this.heroHeight,
    required this.h1Size,
    required this.h1Height,
    required this.h2Size,
    required this.h2Height,
    required this.bodySize,
    required this.bodyHeight,
    required this.captionSize,
    required this.captionHeight,
    required this.kpiSize,
    required this.kpiHeight,
  });

  final double heroSize;
  final double heroHeight;
  final double h1Size;
  final double h1Height;
  final double h2Size;
  final double h2Height;
  final double bodySize;
  final double bodyHeight;
  final double captionSize;
  final double captionHeight;
  final double kpiSize;
  final double kpiHeight;

  static const desktop = T1Type(
    heroSize: 40,
    heroHeight: 50 / 40,
    h1Size: 28,
    h1Height: 38 / 28,
    h2Size: 18,
    h2Height: 28 / 18,
    bodySize: 15,
    bodyHeight: 26 / 15,
    captionSize: 13,
    captionHeight: 20 / 13,
    kpiSize: 32,
    kpiHeight: 38 / 32,
  );

  static const phone = T1Type(
    heroSize: 30,
    heroHeight: 38 / 30,
    h1Size: 24,
    h1Height: 32 / 24,
    h2Size: 17,
    h2Height: 26 / 17,
    bodySize: 15,
    bodyHeight: 25 / 15,
    captionSize: 12,
    captionHeight: 18 / 12,
    kpiSize: 28,
    kpiHeight: 34 / 28,
  );

  TextStyle hero({Color color = T1Tokens.textPrimary, String? family}) => TextStyle(
        fontFamily: family,
        fontSize: heroSize,
        fontWeight: FontWeight.w700,
        height: heroHeight,
        letterSpacing: 0,
        color: color,
      );

  TextStyle h1({Color color = T1Tokens.textPrimary, String? family}) => TextStyle(
        fontFamily: family,
        fontSize: h1Size,
        fontWeight: FontWeight.w600,
        height: h1Height,
        letterSpacing: 0,
        color: color,
      );

  TextStyle h2({Color color = T1Tokens.textPrimary, String? family}) => TextStyle(
        fontFamily: family,
        fontSize: h2Size,
        fontWeight: FontWeight.w600,
        height: h2Height,
        letterSpacing: 0,
        color: color,
      );

  TextStyle body({Color color = T1Tokens.textPrimary, String? family}) => TextStyle(
        fontFamily: family,
        fontSize: bodySize,
        fontWeight: FontWeight.w400,
        height: bodyHeight,
        letterSpacing: 0,
        color: color,
      );

  TextStyle caption({Color color = T1Tokens.textWeak, FontWeight weight = FontWeight.w400, String? family}) => TextStyle(
        fontFamily: family,
        fontSize: captionSize,
        fontWeight: weight,
        height: captionHeight,
        letterSpacing: 0,
        color: color,
      );

  TextStyle kpi({Color color = T1Tokens.textPrimary, String? family}) => TextStyle(
        fontFamily: family,
        fontSize: kpiSize,
        fontWeight: FontWeight.w700,
        height: kpiHeight,
        letterSpacing: 0,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
