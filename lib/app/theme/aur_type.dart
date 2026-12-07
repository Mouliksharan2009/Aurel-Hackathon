import 'package:flutter/material.dart';

import 'aur_colors.dart';

/// Typography helpers. Instrument Serif is reserved for editorial moments;
/// IBM Plex Sans runs the product UI; Plex Mono is used for metadata.
abstract final class AurType {
  static const serif = 'InstrumentSerif';
  static const sans = 'PlexSans';
  static const mono = 'PlexMono';

  static TextStyle display(
    BuildContext context, {
    double size = 44,
    double height = 0.98,
    FontStyle style = FontStyle.normal,
    Color? color,
    TextAlign? textAlign,
  }) {
    return TextStyle(
      fontFamily: serif,
      fontSize: size,
      height: height,
      fontStyle: style,
      color: color ?? context.aur.ink,
      letterSpacing: -0.4,
    );
  }

  static TextStyle serifText(
    BuildContext context, {
    double size = 20,
    Color? color,
    FontStyle style = FontStyle.normal,
    double height = 1.05,
  }) {
    return TextStyle(
      fontFamily: serif,
      fontSize: size,
      fontStyle: style,
      color: color ?? context.aur.ink,
      height: height,
      letterSpacing: -0.2,
    );
  }

  static TextStyle sansStyle(
    BuildContext context, {
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.45,
    double letterSpacing = 0,
  }) {
    return TextStyle(
      fontFamily: sans,
      fontSize: size,
      fontWeight: weight,
      color: color ?? context.aur.ink,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle label(
    BuildContext context, {
    Color? color,
    double size = 10.5,
    double letterSpacing = 1.7,
    FontWeight weight = FontWeight.w500,
  }) {
    return TextStyle(
      fontFamily: mono,
      fontSize: size,
      fontWeight: weight,
      color: color ?? context.aur.inkMuted,
      letterSpacing: letterSpacing,
      height: 1.2,
    );
  }

  static TextStyle monoStyle(
    BuildContext context, {
    double size = 12,
    Color? color,
    FontWeight weight = FontWeight.w400,
    double height = 1.3,
  }) {
    return TextStyle(
      fontFamily: mono,
      fontSize: size,
      fontWeight: weight,
      color: color ?? context.aur.inkMuted,
      height: height,
    );
  }
}
