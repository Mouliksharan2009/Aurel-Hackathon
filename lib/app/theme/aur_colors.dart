import 'package:flutter/material.dart';

/// AUREL's visual language: obsidian, warm ivory and brushed brass.
@immutable
class AurPalette extends ThemeExtension<AurPalette> {
  const AurPalette({
    required this.bg,
    required this.bgSoft,
    required this.surface,
    required this.surfaceHigh,
    required this.hairline,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.brass,
    required this.brassSoft,
    required this.brassDeep,
    required this.success,
    required this.danger,
    required this.dangerSoft,
    required this.screenGlow,
    required this.isDark,
  });

  final Color bg;
  final Color bgSoft;
  final Color surface;
  final Color surfaceHigh;
  final Color hairline;
  final Color ink;
  final Color inkMuted;
  final Color inkFaint;
  final Color brass;
  final Color brassSoft;
  final Color brassDeep;
  final Color success;
  final Color danger;
  final Color dangerSoft;
  final Color screenGlow;
  final bool isDark;

  static const dark = AurPalette(
    bg: Color(0xFF08080A),
    bgSoft: Color(0xFF0E0E11),
    surface: Color(0xFF141418),
    surfaceHigh: Color(0xFF1C1C21),
    hairline: Color(0xFF27272D),
    ink: Color(0xFFF3EFE6),
    inkMuted: Color(0xFFA9A397),
    inkFaint: Color(0xFF7D796F),
    brass: Color(0xFFD9B873),
    brassSoft: Color(0xFFEBD5A3),
    brassDeep: Color(0xFF8C6A2D),
    success: Color(0xFF83C9A2),
    danger: Color(0xFFE37C6B),
    dangerSoft: Color(0xFF2A1512),
    screenGlow: Color(0xFFD9B873),
    isDark: true,
  );

  static const light = AurPalette(
    bg: Color(0xFFF3EFE7),
    bgSoft: Color(0xFFEDE8DE),
    surface: Color(0xFFFCFAF5),
    surfaceHigh: Color(0xFFEDE7DA),
    hairline: Color(0xFFDDD4C4),
    ink: Color(0xFF17150F),
    inkMuted: Color(0xFF655F53),
    inkFaint: Color(0xFF8A8172),
    brass: Color(0xFF8B682B),
    brassSoft: Color(0xFFB7934F),
    brassDeep: Color(0xFF5E4516),
    success: Color(0xFF2F6C4B),
    danger: Color(0xFFAB3A2A),
    dangerSoft: Color(0xFFF5E1DC),
    screenGlow: Color(0xFFB7934F),
    isDark: false,
  );

  Color brassAlpha(double alpha) => brass.withValues(alpha: alpha);
  Color inkAlpha(double alpha) => ink.withValues(alpha: alpha);

  /// Brass that stays legible as text on the active surface.
  Color get brassText => isDark ? brassSoft : brass;

  @override
  AurPalette copyWith({
    Color? bg,
    Color? bgSoft,
    Color? surface,
    Color? surfaceHigh,
    Color? hairline,
    Color? ink,
    Color? inkMuted,
    Color? inkFaint,
    Color? brass,
    Color? brassSoft,
    Color? brassDeep,
    Color? success,
    Color? danger,
    Color? dangerSoft,
    Color? screenGlow,
    bool? isDark,
  }) {
    return AurPalette(
      bg: bg ?? this.bg,
      bgSoft: bgSoft ?? this.bgSoft,
      surface: surface ?? this.surface,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      hairline: hairline ?? this.hairline,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      inkFaint: inkFaint ?? this.inkFaint,
      brass: brass ?? this.brass,
      brassSoft: brassSoft ?? this.brassSoft,
      brassDeep: brassDeep ?? this.brassDeep,
      success: success ?? this.success,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      screenGlow: screenGlow ?? this.screenGlow,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  AurPalette lerp(ThemeExtension<AurPalette>? other, double t) {
    if (other is! AurPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AurPalette(
      bg: mix(bg, other.bg),
      bgSoft: mix(bgSoft, other.bgSoft),
      surface: mix(surface, other.surface),
      surfaceHigh: mix(surfaceHigh, other.surfaceHigh),
      hairline: mix(hairline, other.hairline),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      inkFaint: mix(inkFaint, other.inkFaint),
      brass: mix(brass, other.brass),
      brassSoft: mix(brassSoft, other.brassSoft),
      brassDeep: mix(brassDeep, other.brassDeep),
      success: mix(success, other.success),
      danger: mix(danger, other.danger),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
      screenGlow: mix(screenGlow, other.screenGlow),
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension AurContext on BuildContext {
  AurPalette get aur => Theme.of(this).extension<AurPalette>() ?? AurPalette.dark;
  bool get isDark => aur.isDark;
}
