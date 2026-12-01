import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_text_styles.dart';

/// User-selectable appearance modes.
enum AppThemeMode {
  system('System Default', 'Follows your device light or dark setting'),
  light('Light Mode', 'Clean, bright standard appearance'),
  dark('Dark Mode', 'Standard dark theme'),
  oled('OLED / True Black', 'Pure black (#000000) for OLED battery & deep contrast'),
  dim('Dim / Night Mode', 'Muted dark slate & navy to reduce low-light glare'),
  sepia('Sepia / Reading', 'Warm paper-like tones to ease eye strain'),
  highContrast('High Contrast', 'Boosted color & border contrast for legibility');

  const AppThemeMode(this.label, this.description);
  final String label;
  final String description;
}

/// Material 3 themes built from centralised tokens.
class AppTheme {
  const AppTheme._();

  static ThemeData get light => _buildFromBrightness(Brightness.light);

  static ThemeData get dark => _buildFromBrightness(Brightness.dark);

  static ThemeData get oled {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: Brightness.dark,
    );
    return _build(
      baseScheme.copyWith(
        surface: const Color(0xFF000000),
        surfaceContainerLowest: const Color(0xFF000000),
        surfaceContainerLow: const Color(0xFF0A0A0A),
        surfaceContainer: const Color(0xFF101010),
        surfaceContainerHigh: const Color(0xFF171717),
        surfaceContainerHighest: const Color(0xFF1F1F1F),
        onSurface: const Color(0xFFFFFFFF),
        outlineVariant: const Color(0xFF2C2C2C),
      ),
    );
  }

  static ThemeData get dim {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4A78B8),
      brightness: Brightness.dark,
    );
    return _build(
      baseScheme.copyWith(
        surface: const Color(0xFF15202B),
        surfaceContainerLowest: const Color(0xFF111A23),
        surfaceContainerLow: const Color(0xFF1E2732),
        surfaceContainer: const Color(0xFF222E3A),
        surfaceContainerHigh: const Color(0xFF273340),
        surfaceContainerHighest: const Color(0xFF2F3D4C),
        onSurface: const Color(0xFFE7E9EA),
        onSurfaceVariant: const Color(0xFF9BA8B5),
        outlineVariant: const Color(0xFF38444D),
      ),
    );
  }

  static ThemeData get sepia {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF7A4E24),
      brightness: Brightness.light,
    );
    return _build(
      baseScheme.copyWith(
        primary: const Color(0xFF7A4E24),
        onPrimary: const Color(0xFFFFFBF2),
        primaryContainer: const Color(0xFFE6D0AF),
        onPrimaryContainer: const Color(0xFF2E1B0A),
        surface: const Color(0xFFF4ECD8),
        surfaceContainerLowest: const Color(0xFFFAF4E6),
        surfaceContainerLow: const Color(0xFFEDE0C8),
        surfaceContainer: const Color(0xFFE8D8BC),
        surfaceContainerHigh: const Color(0xFFE2CFAF),
        surfaceContainerHighest: const Color(0xFFD9C3A0),
        onSurface: const Color(0xFF3E2F20),
        onSurfaceVariant: const Color(0xFF6B5642),
        outlineVariant: const Color(0xFFCBB696),
      ),
    );
  }

  static ThemeData get highContrast {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF00E5FF),
      brightness: Brightness.dark,
    );
    return _build(
      baseScheme.copyWith(
        primary: const Color(0xFF00E5FF),
        onPrimary: const Color(0xFF000000),
        primaryContainer: const Color(0xFF004F59),
        onPrimaryContainer: const Color(0xFFFFFFFF),
        secondary: const Color(0xFFFFD600),
        onSecondary: const Color(0xFF000000),
        surface: const Color(0xFF000000),
        surfaceContainerLowest: const Color(0xFF000000),
        surfaceContainerLow: const Color(0xFF0D0D0D),
        surfaceContainer: const Color(0xFF141414),
        surfaceContainerHigh: const Color(0xFF1C1C1C),
        surfaceContainerHighest: const Color(0xFF242424),
        onSurface: const Color(0xFFFFFFFF),
        onSurfaceVariant: const Color(0xFFE0E0E0),
        outline: const Color(0xFFFFFFFF),
        outlineVariant: const Color(0xFFFFFFFF),
        error: const Color(0xFFFF5252),
        onError: const Color(0xFF000000),
      ),
      borderWidth: 1.5,
    );
  }

  static ThemeData forMode(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.system:
      case AppThemeMode.light:
        return light;
      case AppThemeMode.dark:
        return dark;
      case AppThemeMode.oled:
        return oled;
      case AppThemeMode.dim:
        return dim;
      case AppThemeMode.sepia:
        return sepia;
      case AppThemeMode.highContrast:
        return highContrast;
    }
  }

  static ThemeData _buildFromBrightness(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: brightness,
    );
    return _build(scheme);
  }

  static ThemeData _build(ColorScheme scheme, {double borderWidth = 1}) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: scheme.brightness,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
    );

    return base.copyWith(
      textTheme: AppTextStyles.textTheme(base.textTheme),
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 2,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: BorderSide(color: scheme.outlineVariant, width: borderWidth),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: scheme.outlineVariant, width: borderWidth),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: scheme.outlineVariant, width: borderWidth),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(AppSpacing.minTapTarget, AppSpacing.minTapTarget),
          shape: shape,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(AppSpacing.minTapTarget, AppSpacing.minTapTarget),
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(AppSpacing.minTapTarget, AppSpacing.minTapTarget),
          shape: shape,
          side: BorderSide(color: scheme.outline, width: borderWidth),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(AppSpacing.minTapTarget, AppSpacing.minTapTarget),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
    );
  }
}
