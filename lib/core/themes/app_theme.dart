import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ═════════════════════════════════════════════════════════════════════════════
// APP COLORS
// Centralised color palette: Deep Navy + Safety Orange design system.
// ═════════════════════════════════════════════════════════════════════════════

abstract final class AppColors {
  // ── Primary Brand ─────────────────────────────────────────────────────────
  /// Deep Navy – AppBar, primary buttons, backgrounds.
  static const Color primary        = Color(0xFF0B1D3A);
  static const Color primaryDark    = Color(0xFF060F1E);
  static const Color primaryLight   = Color(0xFF1A3560);

  // ── Accent ────────────────────────────────────────────────────────────────
  /// Safety Orange – CTAs, highlights, badges.
  static const Color accent         = Color(0xFFFF6B35);
  static const Color accentDark     = Color(0xFFCC5229);
  static const Color accentLight    = Color(0xFFFF8C5A);

  // ── Semantic ──────────────────────────────────────────────────────────────
  static const Color success        = Color(0xFF00C853);
  static const Color successLight   = Color(0xFF69F0AE);
  static const Color warning        = Color(0xFFFFAB00);
  static const Color error          = Color(0xFFEF5350);
  static const Color info           = Color(0xFF29B6F6);

  // ── Attendance Status ─────────────────────────────────────────────────────
  static const Color present        = Color(0xFF00C853);
  static const Color late           = Color(0xFFFFAB00);
  static const Color absent         = Color(0xFFEF5350);
  static const Color halfDay        = Color(0xFF29B6F6);
  static const Color leave          = Color(0xFFAB47BC);

  // ── Light Background & Surface ────────────────────────────────────────────
  static const Color background     = Color(0xFFF4F6FA);
  static const Color surface        = Color(0xFFFFFFFF);
  static const Color cardSurface    = Color(0xFFFFFFFF);
  static const Color border         = Color(0xFFDDE2EA);
  static const Color divider        = Color(0xFFEEF0F5);

  // ── Dark Background & Surface ─────────────────────────────────────────────
  static const Color darkBackground = Color(0xFF060F1E);
  static const Color darkSurface    = Color(0xFF0B1D3A);
  static const Color darkCard       = Color(0xFF112244);
  static const Color darkBorder     = Color(0xFF1E3A5F);
  static const Color darkDivider    = Color(0xFF1A2E4A);

  // ── Text ──────────────────────────────────────────────────────────────────
  static const Color textPrimary    = Color(0xFF0B1D3A);
  static const Color textSecondary  = Color(0xFF6B7A99);
  static const Color textDisabled   = Color(0xFFBCC4D4);
  static const Color textOnPrimary  = Color(0xFFFFFFFF);
  static const Color textOnDark     = Color(0xFFE8EEF8);
  static const Color textOnDarkMuted= Color(0xFF8BA0C4);

  // ── Gradients ─────────────────────────────────────────────────────────────
  static const LinearGradient navyGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryLight, primaryDark],
  );

  static const LinearGradient orangeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentLight, accentDark],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [primary, primaryDark],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF112244), Color(0xFF0B1D3A)],
  );
}

// ═════════════════════════════════════════════════════════════════════════════
// APP TEXT STYLES
// ═════════════════════════════════════════════════════════════════════════════

abstract final class AppTextStyles {
  // Headings
  static const TextStyle h1 = TextStyle(
    fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.8, height: 1.2,
  );
  static const TextStyle h2 = TextStyle(
    fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, height: 1.25,
  );
  static const TextStyle h3 = TextStyle(
    fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.3, height: 1.3,
  );
  static const TextStyle h4 = TextStyle(
    fontSize: 18, fontWeight: FontWeight.w600, height: 1.35,
  );
  static const TextStyle h5 = TextStyle(
    fontSize: 16, fontWeight: FontWeight.w600, height: 1.4,
  );

  // Body
  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16, fontWeight: FontWeight.w400, height: 1.6,
  );
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14, fontWeight: FontWeight.w400, height: 1.57,
  );
  static const TextStyle bodySmall = TextStyle(
    fontSize: 12, fontWeight: FontWeight.w400, height: 1.5,
  );

  // Labels
  static const TextStyle labelLarge = TextStyle(
    fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.1,
  );
  static const TextStyle labelMedium = TextStyle(
    fontSize: 12, fontWeight: FontWeight.w500, letterSpacing: 0.5,
  );
  static const TextStyle labelSmall = TextStyle(
    fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.5,
  );

  // Special
  static const TextStyle overline = TextStyle(
    fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 1.5,
  );
  static const TextStyle caption = TextStyle(
    fontSize: 11, fontWeight: FontWeight.w400, letterSpacing: 0.2,
  );
  static const TextStyle button = TextStyle(
    fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.0,
  );
  static const TextStyle kpiValue = TextStyle(
    fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -1.0, height: 1.1,
  );
}

// ═════════════════════════════════════════════════════════════════════════════
// APP THEME
// ═════════════════════════════════════════════════════════════════════════════

abstract final class AppTheme {
  // ── Shared Typography ──────────────────────────────────────────────────────

  static const TextTheme _textTheme = TextTheme(
    displayLarge:  TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.8),
    displayMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5),
    displaySmall:  TextStyle(fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.3),
    headlineLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    headlineMedium:TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    headlineSmall: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    titleLarge:    TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    titleMedium:   TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    titleSmall:    TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
    bodyLarge:     TextStyle(fontSize: 16, fontWeight: FontWeight.w400, height: 1.6),
    bodyMedium:    TextStyle(fontSize: 14, fontWeight: FontWeight.w400, height: 1.57),
    bodySmall:     TextStyle(fontSize: 12, fontWeight: FontWeight.w400, height: 1.5),
    labelLarge:    TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.5),
    labelMedium:   TextStyle(fontSize: 12, fontWeight: FontWeight.w500, letterSpacing: 0.5),
    labelSmall:    TextStyle(fontSize: 11, fontWeight: FontWeight.w400, letterSpacing: 0.5),
  );

  // ── Shared Shape ───────────────────────────────────────────────────────────

  static final CardThemeData _cardTheme = CardThemeData(
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
  );

  // ── Shared Button Shapes ───────────────────────────────────────────────────

  static final _buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );

  static final _elevatedButtonTheme = ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.accent,
      foregroundColor: Colors.white,
      disabledBackgroundColor: AppColors.textDisabled,
      disabledForegroundColor: Colors.white54,
      elevation: 0,
      shadowColor: AppColors.accent.withValues(alpha: 0.4),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
      shape: _buttonShape,
      textStyle: AppTextStyles.button,
      minimumSize: const Size.fromHeight(52),
    ),
  );

  static final _outlinedButtonTheme = OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.accent,
      side: const BorderSide(color: AppColors.accent, width: 1.5),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
      shape: _buttonShape,
      textStyle: AppTextStyles.button,
      minimumSize: const Size.fromHeight(52),
    ),
  );

  static final _textButtonTheme = TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: AppColors.accent,
      textStyle: AppTextStyles.labelLarge,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
  );

  // ── Shared FAB ────────────────────────────────────────────────────────────

  static const _fabTheme = FloatingActionButtonThemeData(
    backgroundColor: AppColors.accent,
    foregroundColor: Colors.white,
    elevation: 4,
    shape: CircleBorder(),
  );

  // ── Shared Chip ───────────────────────────────────────────────────────────

  static final _chipTheme = ChipThemeData(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    side: BorderSide.none,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  );

  // ── Shared Bottom Nav ─────────────────────────────────────────────────────

  static const _bottomNavThemeLight = BottomNavigationBarThemeData(
    type: BottomNavigationBarType.fixed,
    selectedItemColor: AppColors.accent,
    unselectedItemColor: AppColors.textSecondary,
    backgroundColor: AppColors.surface,
    elevation: 8,
    selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
    unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
  );

  static const _bottomNavThemeDark = BottomNavigationBarThemeData(
    type: BottomNavigationBarType.fixed,
    selectedItemColor: AppColors.accent,
    unselectedItemColor: AppColors.textOnDarkMuted,
    backgroundColor: AppColors.darkSurface,
    elevation: 8,
    selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
    unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
  );

  // ══════════════════════════════════════════════════════════════════════════
  // LIGHT THEME
  // ══════════════════════════════════════════════════════════════════════════

  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.light(
        primary:          AppColors.primary,
        primaryContainer: AppColors.primaryLight,
        secondary:        AppColors.accent,
        secondaryContainer: AppColors.accentLight.withValues(alpha: 0.2),
        tertiary:         AppColors.info,
        error:            AppColors.error,
        surface:          AppColors.surface,
        onPrimary:        Colors.white,
        onSecondary:      Colors.white,
        onTertiary:       Colors.white,
        onError:          Colors.white,
        onSurface:        AppColors.textPrimary,
        surfaceContainerHighest: AppColors.background,
        outline:          AppColors.border,
        outlineVariant:   AppColors.divider,
      ),
      scaffoldBackgroundColor: AppColors.background,
      textTheme: _textTheme.apply(
        bodyColor:    AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      cardTheme: _cardTheme.copyWith(
        color: AppColors.cardSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: AppColors.primary.withValues(alpha: 0.08),
        elevation: 2,
      ),
      elevatedButtonTheme: _elevatedButtonTheme,
      outlinedButtonTheme: _outlinedButtonTheme,
      textButtonTheme: _textButtonTheme,
      floatingActionButtonTheme: _fabTheme,
      chipTheme: _chipTheme,
      bottomNavigationBarTheme: _bottomNavThemeLight,
      appBarTheme: const AppBarTheme(
        backgroundColor:    AppColors.primary,
        foregroundColor:    Colors.white,
        elevation:          0,
        scrolledUnderElevation: 2,
        centerTitle:        true,
        shadowColor:        Colors.black26,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor:           Colors.transparent,
          statusBarIconBrightness:  Brightness.light,
          statusBarBrightness:      Brightness.dark,
        ),
        titleTextStyle: TextStyle(
          color:       Colors.white,
          fontSize:    18,
          fontWeight:  FontWeight.w700,
          letterSpacing: 0.5,
        ),
        iconTheme: IconThemeData(color: Colors.white),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled:       true,
        fillColor:    AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
        labelStyle:    const TextStyle(color: AppColors.textSecondary, fontSize: 14),
        hintStyle:     const TextStyle(color: AppColors.textDisabled, fontSize: 14),
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
      ),
      dividerTheme: const DividerThemeData(
        color:     AppColors.divider,
        thickness: 1,
        space:     1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.accent;
          return AppColors.textDisabled;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.accent.withValues(alpha: 0.3);
          }
          return AppColors.border;
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color:            AppColors.accent,
        linearTrackColor: AppColors.border,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor:  AppColors.primary,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        behavior: SnackBarBehavior.floating,
        actionTextColor: AppColors.accent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: const TextStyle(
          color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700,
        ),
        contentTextStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: AppColors.accent,
        textColor: Colors.white,
        textStyle: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // DARK THEME
  // ══════════════════════════════════════════════════════════════════════════

  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary:          AppColors.accent,
        primaryContainer: AppColors.primaryLight,
        secondary:        AppColors.accentLight,
        secondaryContainer: AppColors.accent.withValues(alpha: 0.2),
        tertiary:         AppColors.info,
        error:            AppColors.error,
        surface:          AppColors.darkSurface,
        onPrimary:        Colors.white,
        onSecondary:      Colors.white,
        onTertiary:       Colors.white,
        onError:          Colors.white,
        onSurface:        AppColors.textOnDark,
        surfaceContainerHighest: AppColors.darkBackground,
        outline:          AppColors.darkBorder,
        outlineVariant:   AppColors.darkDivider,
      ),
      scaffoldBackgroundColor: AppColors.darkBackground,
      textTheme: _textTheme.apply(
        bodyColor:    AppColors.textOnDark,
        displayColor: AppColors.textOnDark,
      ),
      cardTheme: _cardTheme.copyWith(
        color: AppColors.darkCard,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: 0.4),
        elevation: 2,
      ),
      elevatedButtonTheme: _elevatedButtonTheme,
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.accent,
          side: const BorderSide(color: AppColors.accent, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
          shape: _buttonShape,
          textStyle: AppTextStyles.button,
          minimumSize: const Size.fromHeight(52),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accentLight,
          textStyle: AppTextStyles.labelLarge,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      ),
      floatingActionButtonTheme: _fabTheme,
      chipTheme: _chipTheme.copyWith(
        backgroundColor: AppColors.darkCard,
        labelStyle: const TextStyle(color: AppColors.textOnDark),
      ),
      bottomNavigationBarTheme: _bottomNavThemeDark,
      appBarTheme: AppBarTheme(
        backgroundColor:    AppColors.darkSurface,
        foregroundColor:    AppColors.textOnDark,
        elevation:          0,
        scrolledUnderElevation: 2,
        shadowColor:        Colors.black45,
        centerTitle:        true,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor:           Colors.transparent,
          statusBarIconBrightness:  Brightness.light,
          statusBarBrightness:      Brightness.dark,
        ),
        titleTextStyle: const TextStyle(
          color:       AppColors.textOnDark,
          fontSize:    18,
          fontWeight:  FontWeight.w700,
          letterSpacing: 0.5,
        ),
        iconTheme: const IconThemeData(color: AppColors.textOnDark),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled:       true,
        fillColor:    AppColors.darkCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.darkBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.darkBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
        labelStyle:    const TextStyle(color: AppColors.textOnDarkMuted, fontSize: 14),
        hintStyle:     const TextStyle(color: AppColors.textOnDarkMuted, fontSize: 14),
        prefixIconColor: AppColors.textOnDarkMuted,
        suffixIconColor: AppColors.textOnDarkMuted,
      ),
      dividerTheme: const DividerThemeData(
        color:     AppColors.darkDivider,
        thickness: 1,
        space:     1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.accent;
          return AppColors.textOnDarkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.accent.withValues(alpha: 0.35);
          }
          return AppColors.darkBorder;
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color:            AppColors.accent,
        linearTrackColor: AppColors.darkBorder,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor:  AppColors.darkCard,
        contentTextStyle: const TextStyle(color: AppColors.textOnDark, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        behavior: SnackBarBehavior.floating,
        actionTextColor: AppColors.accent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: const TextStyle(
          color: AppColors.textOnDark, fontSize: 18, fontWeight: FontWeight.w700,
        ),
        contentTextStyle: const TextStyle(color: AppColors.textOnDarkMuted, fontSize: 14),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.darkCard.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.darkBorder),
        ),
        textStyle: const TextStyle(color: AppColors.textOnDark, fontSize: 12),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: AppColors.accent,
        textColor: Colors.white,
        textStyle: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// THEME NOTIFIER  (Riverpod StateNotifier for dark-mode toggle)
// ═════════════════════════════════════════════════════════════════════════════

/// Holds the current [ThemeMode] and persists it via [SharedPreferences].
/// Wire up in main.dart:
///
/// ```dart
/// final themeNotifierProvider =
///     StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) => ThemeNotifier());
/// ```
class ThemeNotifier extends ChangeNotifier {
  ThemeMode _mode;

  ThemeNotifier({ThemeMode initialMode = ThemeMode.system})
      : _mode = initialMode;

  ThemeMode get mode => _mode;
  bool get isDark => _mode == ThemeMode.dark;

  void setDark()   { _mode = ThemeMode.dark;   notifyListeners(); }
  void setLight()  { _mode = ThemeMode.light;  notifyListeners(); }
  void setSystem() { _mode = ThemeMode.system; notifyListeners(); }

  void toggle() {
    _mode = _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }
}
