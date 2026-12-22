import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/task.dart';

/// Palette: blue-tinted dark neutrals in clearly separated steps, a sky-blue
/// accent, and one hue per kind of task. Amber and coral only carry meaning
/// (streaks, due dates, destructive actions).
abstract final class AppColors {
  static const Color background = Color(0xFF0A0E15);
  static const Color sheet = Color(0xFF111723);
  static const Color surface = Color(0xFF192130);
  static const Color surfaceRaised = Color(0xFF263145);
  static const Color divider = Color(0xFF2E3A50);

  static const Color text = Color(0xFFEEF1F6);
  static const Color textSecondary = Color(0xFFB0BBCB);
  static const Color textTertiary = Color(0xFF8D9AAE);

  static const Color accent = Color(0xFF7DB4FF);
  static const Color onAccent = Color(0xFF0B1626);

  static const Color essential = accent;
  static const Color flexible = Color(0xFFB3A1FF);
  static const Color oneTime = Color(0xFFF29BC1);
  static const Color goal = Color(0xFF5FD0D6);

  static const Color amber = Color(0xFFF0BE6B);
  static const Color coral = Color(0xFFFF9488);

  static Color ofKind(TaskKind kind) => switch (kind) {
    TaskKind.essential => essential,
    TaskKind.flexible => flexible,
    TaskKind.oneTime => oneTime,
    TaskKind.goal => goal,
  };

  /// [base] with a hint of [hue], for backgrounds that belong to a kind.
  static Color tint(Color hue, Color base, double strength) =>
      Color.alphaBlend(hue.withValues(alpha: strength), base);
}

abstract final class AppSpacing {
  /// Horizontal page margin.
  static const double page = 20;

  /// Smallest comfortable touch target.
  static const double touch = 48;
  static const double radius = 14;
  static const double panelRadius = 20;
  static const double sheetRadius = 24;
}

abstract final class AppDurations {
  static const Duration quick = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 260);

  /// How long a task stays in place after being completed, before the list
  /// rearranges itself. Long enough to mark several tasks in a row without a
  /// row sliding under the next tap.
  static const Duration settle = Duration(seconds: 2);
}

abstract final class AppTheme {
  static const SystemUiOverlayStyle systemBars = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarContrastEnforced: false,
  );

  static final Map<TaskKind, ThemeData> _kindThemes = {};

  /// The app theme with the hue of [kind] in place of the accent.
  static ThemeData ofKind(TaskKind kind) =>
      _kindThemes[kind] ??= dark(accent: AppColors.ofKind(kind));

  static ThemeData dark({Color accent = AppColors.accent}) {
    final accentMuted = AppColors.tint(accent, AppColors.surface, .28);
    final scheme = ColorScheme.dark(
      primary: accent,
      onPrimary: AppColors.onAccent,
      primaryContainer: accentMuted,
      onPrimaryContainer: accent,
      secondary: accent,
      onSecondary: AppColors.onAccent,
      secondaryContainer: accentMuted,
      onSecondaryContainer: accent,
      error: AppColors.coral,
      onError: AppColors.onAccent,
      surface: AppColors.background,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerLowest: AppColors.background,
      surfaceContainerLow: AppColors.surface,
      surfaceContainer: AppColors.surface,
      surfaceContainerHigh: AppColors.surface,
      surfaceContainerHighest: AppColors.surfaceRaised,
      outline: AppColors.textTertiary,
      outlineVariant: AppColors.divider,
      inverseSurface: AppColors.surfaceRaised,
      onInverseSurface: AppColors.text,
      inversePrimary: accent,
    );
    const textTheme = TextTheme(
      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.4,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: AppColors.textSecondary,
      ),
      labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      labelMedium: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      labelSmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
    );
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radius),
    );

    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: 'Rubik',
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.background,
      splashFactory: InkSparkle.splashFactory,
    );
    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: AppColors.text,
        ),
        systemOverlayStyle: systemBars,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),
      iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: AppColors.onAccent,
        elevation: 2,
        highlightElevation: 2,
        shape: const CircleBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, AppSpacing.touch),
          shape: rounded,
          textStyle: base.textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          shape: rounded,
          textStyle: base.textTheme.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceRaised,
        selectedColor: accentMuted,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        showCheckmark: false,
        labelStyle: base.textTheme.labelMedium?.copyWith(color: AppColors.text),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceRaised,
        hintStyle: base.textTheme.bodyLarge?.copyWith(
          color: AppColors.textTertiary,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          borderSide: BorderSide.none,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.onAccent
              : AppColors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? accent
              : AppColors.surfaceRaised,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.sheet,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.sheetRadius),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.sheetRadius),
        ),
        titleTextStyle: base.textTheme.titleMedium?.copyWith(
          color: AppColors.text,
        ),
        contentTextStyle: base.textTheme.bodyMedium?.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: rounded,
        textStyle: base.textTheme.bodyMedium?.copyWith(color: AppColors.text),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceRaised,
        contentTextStyle: base.textTheme.bodyMedium?.copyWith(
          color: AppColors.text,
        ),
        actionTextColor: accent,
        behavior: SnackBarBehavior.floating,
        elevation: 3,
        shape: rounded,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.textSecondary,
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.page),
      ),
    );
  }
}
