import 'package:flutter/material.dart';

/// Every colour the UI uses, for both light and dark mode.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color text;
  final Color muted;
  final Color faint;
  final Color accent;
  final Color accentSoft;
  final Color accentBorder;
  final Color onAccent;
  final Color disabledAccent;
  final Color success;
  final Color successSoft;
  final Color warn;
  final Color warnSoft;
  final Color warnBorder;
  final Color ink; // selected chip background
  final Color onInk;

  const AppColors({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.accentSoft,
    required this.accentBorder,
    required this.onAccent,
    required this.disabledAccent,
    required this.success,
    required this.successSoft,
    required this.warn,
    required this.warnSoft,
    required this.warnBorder,
    required this.ink,
    required this.onInk,
  });

  static const light = AppColors(
    bg: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F5F9),
    border: Color(0xFFE2E8F0),
    text: Color(0xFF0F172A),
    muted: Color(0xFF64748B),
    faint: Color(0xFF94A3B8),
    accent: Color(0xFFE11D48),
    accentSoft: Color(0xFFFFF1F2),
    accentBorder: Color(0xFFFECDD3),
    onAccent: Color(0xFFFFFFFF),
    disabledAccent: Color(0xFFFDA4AF),
    success: Color(0xFF059669),
    successSoft: Color(0xFFD1FAE5),
    warn: Color(0xFFB45309),
    warnSoft: Color(0xFFFEF3C7),
    warnBorder: Color(0xFFFBBF24),
    ink: Color(0xFF0F172A),
    onInk: Color(0xFFFFFFFF),
  );

  static const dark = AppColors(
    bg: Color(0xFF050914),
    surface: Color(0xFF0B1120),
    surfaceAlt: Color(0xFF131C31),
    border: Color(0xFF1E293B),
    text: Color(0xFFF8FAFC),
    muted: Color(0xFF94A3B8),
    faint: Color(0xFF64748B),
    accent: Color(0xFFF43F5E),
    accentSoft: Color(0xFF3A0F1C),
    accentBorder: Color(0xFF7F1D2D),
    onAccent: Color(0xFFFFFFFF),
    disabledAccent: Color(0xFF5A1626),
    success: Color(0xFF34D399),
    successSoft: Color(0xFF06382B),
    warn: Color(0xFFFBBF24),
    warnSoft: Color(0xFF3B2A06),
    warnBorder: Color(0xFF8A6410),
    ink: Color(0xFFF8FAFC),
    onInk: Color(0xFF0F172A),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) =>
      other is AppColors ? (t < .5 ? this : other) : this;
}

extension ThemeX on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColors>()!;

  /// Screen-size factor: 1.0 on a 1280dp-wide tablet, smaller on small
  /// tablets, larger on big ones. Text and key sizes follow it.
  double get k => (MediaQuery.of(this).size.width / 1280).clamp(.85, 1.4).toDouble();
  double u(double v) => v * k;
}

/// UI text: Plus Jakarta Sans. Colour is inherited unless given.
TextStyle sans(double size,
        {FontWeight w = FontWeight.w500,
        Color? color,
        double? h,
        double ls = 0}) =>
    TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: size,
      fontWeight: w,
      color: color,
      height: h,
      letterSpacing: ls,
    );

/// Numbers (prices, totals, stock): JetBrains Mono.
TextStyle mono(double size,
        {FontWeight w = FontWeight.w600,
        Color? color,
        double? h,
        double ls = 0}) =>
    TextStyle(
      fontFamily: 'JetBrainsMono',
      fontFamilyFallback: const ['PlusJakartaSans'], // mono has no peso sign
      fontSize: size,
      fontWeight: w,
      color: color,
      height: h,
      letterSpacing: ls,
    );

ThemeData buildTheme({required bool dark}) {
  final c = dark ? AppColors.dark : AppColors.light;
  final brightness = dark ? Brightness.dark : Brightness.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'PlusJakartaSans',
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    splashFactory: InkRipple.splashFactory,
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: brightness,
    ).copyWith(
      primary: c.accent,
      onPrimary: Colors.white,
      secondary: c.accent,
      surface: c.surface,
      onSurface: c.text,
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.accent),
    extensions: [c],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'PlusJakartaSans',
      bodyColor: c.text,
      displayColor: c.text,
    ),
  );
}

Color tint(Color c, double o) => c.withAlpha((o * 255).round());
