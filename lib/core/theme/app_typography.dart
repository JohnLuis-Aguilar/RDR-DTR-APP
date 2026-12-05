import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTypography {
  const AppTypography._();

  static TextStyle inter({
    double size = 16,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
    List<FontFeature>? fontFeatures,
  }) => GoogleFonts.inter(
    fontSize: size,
    fontWeight: weight,
    color: color ?? AppColors.ink,
    height: height,
    letterSpacing: letterSpacing,
    fontFeatures: fontFeatures,
  );

  static TextStyle display(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w600,
  }) => inter(
    size: size,
    weight: weight,
    color: color,
    height: 1.1,
    letterSpacing: -size * 0.025,
  );

  static TextStyle h1({Color? color}) => display(28, color: color);

  static TextStyle h2({Color? color}) => display(22, color: color);

  static TextStyle h3({Color? color}) => display(18, color: color);

  static TextStyle body({
    double size = 15,
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => inter(size: size, weight: weight, color: color, height: 1.45);

  static TextStyle strong({double size = 15, Color? color}) =>
      body(size: size, color: color, weight: FontWeight.w600);

  static TextStyle caption({double size = 12, Color? color}) => inter(
    size: size,
    weight: FontWeight.w400,
    color: color ?? AppColors.muted,
    height: 1.4,
  );

  static TextStyle label({Color? color, double size = 12}) => inter(
    size: size,
    weight: FontWeight.w600,
    color: color ?? AppColors.muted,
    letterSpacing: 0.4,
  );

  static TextStyle number({
    double size = 15,
    Color? color,
    FontWeight weight = FontWeight.w600,
  }) => inter(
    size: size,
    weight: weight,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static TextStyle mono({
    double size = 13,
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => GoogleFonts.jetBrainsMono(
    fontSize: size,
    fontWeight: weight,
    color: color ?? AppColors.ink,
  );
}
