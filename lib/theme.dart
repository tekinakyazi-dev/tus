import 'package:flutter/material.dart';

/// Uygulamanın renkleri. Mor-indigo ana renk, yumuşak nötr arka plan.
class AppColors {
  static const primary = Color(0xFF5B4BF5);
  static const primaryDeep = Color(0xFF3A2BD8);
  static const violet = Color(0xFF8B5CF6);
  static const orange = Color(0xFFFF8A4C);
  static const green = Color(0xFF12B886);
  static const teal = Color(0xFF0CA678);
  static const amber = Color(0xFFF59F00);
  static const red = Color(0xFFF03E5E);
  static const pink = Color(0xFFEC4899);
  static const heroGradient = [Color(0xFF7062FF), Color(0xFF4A2FE0)];
}

/// Açık/koyu temaya göre değişen yüzey renkleri.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.text,
    required this.muted,
    required this.note,
    required this.isDark,
  });

  final Color bg, surface, surface2, border, text, muted, note;
  final bool isDark;

  static const light = Palette(
    bg: Color(0xFFF5F5F8),
    surface: Colors.white,
    surface2: Color(0xFFF0F0F5),
    border: Color(0xFFEAEAF0),
    text: Color(0xFF111118),
    muted: Color(0xFF71717F),
    note: Color(0xFFFFF7DB),
    isDark: false,
  );

  static const dark = Palette(
    bg: Color(0xFF0B0B10),
    surface: Color(0xFF16161D),
    surface2: Color(0xFF1F1F28),
    border: Color(0xFF282833),
    text: Color(0xFFF3F3F6),
    muted: Color(0xFF8E8E9C),
    note: Color(0xFF2A2618),
    isDark: true,
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) {
    if (other is! Palette) return this;
    return Palette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      note: Color.lerp(note, other.note, t)!,
      isDark: t < .5 ? isDark : other.isDark,
    );
  }
}

extension PaletteX on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>() ?? Palette.light;
}

const _font = 'Jakarta';

TextStyle _t(double size, FontWeight w, Color c, {double ls = 0, double? h}) =>
    TextStyle(fontFamily: _font, fontSize: size, fontWeight: w, color: c, letterSpacing: ls, height: h);

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.dark ? Palette.dark : Palette.light;
  final cs = ColorScheme.fromSeed(seedColor: AppColors.primary, brightness: b).copyWith(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    outline: p.border,
    outlineVariant: p.border,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface2,
    surfaceContainerHigh: p.surface2,
    surfaceContainerHighest: p.surface2,
  );

  final tt = TextTheme(
    displayMedium: _t(52, FontWeight.w800, p.text, ls: -1.5),
    headlineLarge: _t(30, FontWeight.w800, p.text, ls: -0.9, h: 1.15),
    headlineMedium: _t(26, FontWeight.w800, p.text, ls: -0.7, h: 1.2),
    headlineSmall: _t(22, FontWeight.w800, p.text, ls: -0.5),
    titleLarge: _t(19, FontWeight.w700, p.text, ls: -0.3),
    titleMedium: _t(16, FontWeight.w700, p.text, ls: -0.2),
    titleSmall: _t(14.5, FontWeight.w700, p.text, ls: -0.1),
    bodyLarge: _t(15.5, FontWeight.w500, p.text),
    bodyMedium: _t(14.5, FontWeight.w500, p.text, h: 1.45),
    bodySmall: _t(12.5, FontWeight.w500, p.muted),
    labelLarge: _t(15, FontWeight.w700, p.text),
    labelMedium: _t(13, FontWeight.w600, p.muted),
    labelSmall: _t(11, FontWeight.w700, p.muted, ls: .6),
  );

  final r16 = BorderRadius.circular(16);
  final base = ThemeData(brightness: b, colorScheme: cs, fontFamily: _font);

  return base.copyWith(
    scaffoldBackgroundColor: p.bg,
    textTheme: tt,
    extensions: [p],
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: tt.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: p.border)),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 54),
        shape: const StadiumBorder(),
        textStyle: tt.labelLarge,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: const StadiumBorder(),
        side: BorderSide(color: p.border),
        foregroundColor: p.text,
        textStyle: tt.titleSmall,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.primary, textStyle: tt.titleSmall),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: r16, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: r16, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: r16, borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
      hintStyle: _t(14.5, FontWeight.w500, p.muted),
      labelStyle: _t(14.5, FontWeight.w600, p.muted),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.isDark ? p.surface2 : const Color(0xFF1C1C24),
      contentTextStyle: _t(14, FontWeight.w600, Colors.white),
      actionTextColor: const Color(0xFFB9B0FF),
      shape: RoundedRectangleBorder(borderRadius: r16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: p.border,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      titleTextStyle: tt.titleLarge,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: r16, side: BorderSide(color: p.border)),
      textStyle: tt.titleSmall,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 3,
      highlightElevation: 6,
      shape: const StadiumBorder(),
      extendedTextStyle: tt.labelLarge,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.muted,
      titleTextStyle: _t(15, FontWeight.w600, p.text),
      subtitleTextStyle: tt.bodySmall,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.primary,
      inactiveTrackColor: p.surface2,
      thumbColor: AppColors.primary,
      trackHeight: 6,
      overlayColor: AppColors.primary.withAlpha(30),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primary : p.border,
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelStyle: tt.titleSmall,
      unselectedLabelStyle: tt.titleSmall,
      labelColor: p.text,
      unselectedLabelColor: p.muted,
      indicatorColor: AppColors.primary,
      dividerColor: p.border,
      indicatorSize: TabBarIndicatorSize.label,
    ),
  );
}
