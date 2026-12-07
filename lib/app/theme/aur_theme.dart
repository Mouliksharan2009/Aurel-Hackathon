import 'package:flutter/material.dart';

import 'aur_colors.dart';
import 'aur_type.dart';

ThemeData buildAurTheme(Brightness brightness) {
  final palette = brightness == Brightness.dark ? AurPalette.dark : AurPalette.light;
  final isDark = brightness == Brightness.dark;

  final scheme = ColorScheme.fromSeed(
    seedColor: palette.brass,
    brightness: brightness,
    surface: palette.surface,
  ).copyWith(
    primary: palette.brass,
    onPrimary: isDark ? const Color(0xFF161208) : Colors.white,
    secondary: palette.brassSoft,
    onSecondary: palette.bg,
    surface: palette.surface,
    onSurface: palette.ink,
    surfaceContainerHighest: palette.surfaceHigh,
    onSurfaceVariant: palette.inkMuted,
    outline: palette.hairline,
    error: palette.danger,
    onError: Colors.white,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.bg,
    canvasColor: palette.bg,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
  );

  final textTheme = base.textTheme
      .apply(
        fontFamily: AurType.sans,
        bodyColor: palette.ink,
        displayColor: palette.ink,
      )
      .copyWith(
        displayLarge: TextStyle(
          fontFamily: AurType.serif,
          fontSize: 54,
          height: 0.98,
          letterSpacing: -0.4,
          color: palette.ink,
        ),
        displayMedium: TextStyle(
          fontFamily: AurType.serif,
          fontSize: 44,
          height: 0.98,
          letterSpacing: -0.4,
          color: palette.ink,
        ),
        displaySmall: TextStyle(
          fontFamily: AurType.serif,
          fontSize: 34,
          height: 1,
          letterSpacing: -0.2,
          color: palette.ink,
        ),
        headlineMedium: TextStyle(
          fontFamily: AurType.serif,
          fontSize: 28,
          height: 1.05,
          color: palette.ink,
        ),
        titleLarge: TextStyle(
          fontFamily: AurType.sans,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: palette.ink,
          height: 1.25,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          fontFamily: AurType.sans,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: palette.ink,
          height: 1.35,
        ),
        bodyLarge: TextStyle(
          fontFamily: AurType.sans,
          fontSize: 16,
          color: palette.ink,
          height: 1.5,
        ),
        bodyMedium: TextStyle(
          fontFamily: AurType.sans,
          fontSize: 14,
          color: palette.ink,
          height: 1.5,
        ),
        bodySmall: TextStyle(
          fontFamily: AurType.sans,
          fontSize: 12,
          color: palette.inkMuted,
          height: 1.45,
        ),
        labelLarge: TextStyle(
          fontFamily: AurType.sans,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: palette.ink,
          letterSpacing: 0.1,
        ),
      );

  return base.copyWith(
    textTheme: textTheme,
    extensions: [palette],
    dividerTheme: DividerThemeData(
      color: palette.hairline,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: palette.ink,
      titleTextStyle: TextStyle(
        fontFamily: AurType.sans,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: palette.ink,
        letterSpacing: 0.1,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      hintStyle: TextStyle(
        fontFamily: AurType.sans,
        color: palette.inkFaint,
        fontSize: 14,
      ),
      labelStyle: TextStyle(color: palette.inkMuted, fontFamily: AurType.sans),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: palette.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: palette.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: palette.brass.withValues(alpha: 0.75)),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: palette.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: palette.danger),
      ),
      prefixIconColor: palette.inkMuted,
      suffixIconColor: palette.inkMuted,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: palette.brass,
      inactiveTrackColor: palette.inkFaint.withValues(alpha: 0.34),
      thumbColor: palette.brassSoft,
      overlayColor: palette.brass.withValues(alpha: 0.12),
      trackHeight: 3,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      valueIndicatorColor: palette.surfaceHigh,
      valueIndicatorTextStyle: TextStyle(
        fontFamily: AurType.mono,
        color: palette.ink,
        fontSize: 11,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return palette.bg;
        }
        return palette.inkMuted;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return palette.brass;
        }
        return palette.surfaceHigh;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return Colors.transparent;
        }
        return palette.hairline;
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: palette.surfaceHigh,
      contentTextStyle: TextStyle(
        fontFamily: AurType.sans,
        color: palette.ink,
        fontSize: 13.5,
      ),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: palette.hairline),
      ),
      insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 92),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: palette.surfaceHigh,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.hairline),
      ),
      textStyle: TextStyle(
        fontFamily: AurType.sans,
        fontSize: 11,
        color: palette.ink,
      ),
      waitDuration: const Duration(milliseconds: 450),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.brass,
      linearTrackColor: palette.hairline,
      circularTrackColor: palette.hairline,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: palette.brass,
      selectionColor: palette.brass.withValues(alpha: 0.25),
      selectionHandleColor: palette.brass,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.bgSoft,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: palette.bgSoft,
      modalBarrierColor: Colors.black.withValues(alpha: isDark ? 0.65 : 0.35),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      showDragHandle: false,
    ),
  );
}
