import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'material_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Material 3 Expressive theme for myMusic
//
// Google's Material 3 Expressive design language (announced 2025) evolves
// classic Material 3 with:
//   • a more expressive shape system (rounded buttons instead of full pills,
//     squircle FABs, larger card / dialog radii),
//   • the Google Sans brand typeface,
//   • larger, higher-contrast display typography,
//   • springy, expressive motion,
//   • Material Symbols / Material Icons for iconography.
//
// This theme intentionally forces Google Sans and Material Icons regardless of
// the user's retro font selection, so "Expressive" always reads as Google's
// native look. Dynamic color (Material You) is preserved via ColorScheme.fromSeed.
// ─────────────────────────────────────────────────────────────────────────────

/// Expressive-specific semantic tokens layered on top of [MaterialThemeTokens].
class MaterialExpressiveTokens extends ThemeExtension<MaterialExpressiveTokens> {
  final bool isDark;

  /// Rounded-square ("squircle") corner radius for the FAB — 20dp per spec.
  final double squircleRadius;

  /// Button corner radius — Expressive buttons are "rounded" (~28dp), not pills.
  final double buttonRadius;

  /// Card corner radius — Expressive cards are larger than classic MD3.
  final double cardRadius;

  /// Dialog / bottom-sheet corner radius.
  final double dialogRadius;

  /// Spring motion parameters used by expressive transitions & press states.
  final double springDurationMs;
  final double springDamping;

  const MaterialExpressiveTokens({
    required this.isDark,
    this.squircleRadius = 20.0,
    this.buttonRadius = 28.0,
    this.cardRadius = 24.0,
    this.dialogRadius = 40.0,
    this.springDurationMs = 500.0,
    this.springDamping = 0.7,
  });

  BorderRadius get squircle => BorderRadius.circular(squircleRadius);
  BorderRadius get buttonShape => BorderRadius.circular(buttonRadius);
  BorderRadius get cardShape => BorderRadius.circular(cardRadius);
  BorderRadius get dialogShape => BorderRadius.circular(dialogRadius);

  @override
  MaterialExpressiveTokens copyWith({
    bool? isDark,
    double? squircleRadius,
    double? buttonRadius,
    double? cardRadius,
    double? dialogRadius,
    double? springDurationMs,
    double? springDamping,
  }) {
    return MaterialExpressiveTokens(
      isDark: isDark ?? this.isDark,
      squircleRadius: squircleRadius ?? this.squircleRadius,
      buttonRadius: buttonRadius ?? this.buttonRadius,
      cardRadius: cardRadius ?? this.cardRadius,
      dialogRadius: dialogRadius ?? this.dialogRadius,
      springDurationMs: springDurationMs ?? this.springDurationMs,
      springDamping: springDamping ?? this.springDamping,
    );
  }

  @override
  MaterialExpressiveTokens lerp(
      ThemeExtension<MaterialExpressiveTokens>? other, double t) {
    if (other is! MaterialExpressiveTokens) return this;
    return MaterialExpressiveTokens(
      isDark: other.isDark,
      squircleRadius: squircleRadius,
      buttonRadius: buttonRadius,
      cardRadius: cardRadius,
      dialogRadius: dialogRadius,
      springDurationMs: springDurationMs,
      springDamping: springDamping,
    );
  }
}

/// BuildContext extension for the Expressive tokens.
extension MaterialExpressiveContext on BuildContext {
  bool get isExpressive =>
      Theme.of(this).extension<MaterialExpressiveTokens>() != null;
  MaterialExpressiveTokens? get maybeExpressive =>
      Theme.of(this).extension<MaterialExpressiveTokens>();
  MaterialExpressiveTokens get expressive =>
      Theme.of(this).extension<MaterialExpressiveTokens>()!;
}

/// Builds the complete Material 3 Expressive [ThemeData].
class MaterialExpressiveTheme {
  MaterialExpressiveTheme._();

  /// Canonical Material You seed (deep purple), shared with the MD3 baseline
  /// so Expressive preserves Google's dynamic color identity.
  static const Color _seedColor = Color(0xFF6750A4);

  /// Google Sans is the expressive brand typeface; never overridden by retro font.
  static const String _googleSans = 'Google Sans';

  static String get googleSansFamily =>
      GoogleFonts.googleSans().fontFamily ?? _googleSans;

  static ThemeData lightTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
    );
    return _buildTheme(colorScheme: colorScheme, isDark: false);
  }

  static ThemeData darkTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.dark,
    );
    return _buildTheme(colorScheme: colorScheme, isDark: true);
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required bool isDark,
  }) {
    final fontFamily = googleSansFamily;
    final textTheme = _buildTextTheme(colorScheme.onSurface);

    // Expressive shape tokens (also published as MaterialThemeTokens so every
    // widget already written against the modern tokens picks them up).
    final expressiveTokens = MaterialExpressiveTokens(isDark: isDark);

    final materialTokens = MaterialThemeTokens(
      seedColor: _seedColor,
      isDark: isDark,
      cornerExtraSmall: 8.0, // chips / badges
      cornerSmall: 12.0, // text fields / menus
      cornerMedium: 16.0, // cards
      cornerLarge: 20.0, // FAB / nav
      cornerExtraLarge: 32.0, // dialogs / bottom sheets
      cornerFull: expressiveTokens.buttonRadius, // buttons — rounded, not pill
      surfaceContainerLowest: colorScheme.surfaceContainerLowest,
      surfaceContainerLow: colorScheme.surfaceContainerLow,
      surfaceContainer: colorScheme.surfaceContainer,
      surfaceContainerHigh: colorScheme.surfaceContainerHigh,
      surfaceContainerHighest: colorScheme.surfaceContainerHighest,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      brightness: colorScheme.brightness,
      fontFamily: fontFamily,
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,

      scaffoldBackgroundColor: colorScheme.surface,
      canvasColor: colorScheme.surface,
      cardColor: colorScheme.surfaceContainerHigh,

      // ── Splash / Ripple ─────────────────────────────────────────────────
      splashFactory: InkRipple.splashFactory,
      highlightColor: colorScheme.primary.withValues(alpha: 0.10),

      // ── AppBar ──────────────────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surfaceContainer,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 3,
        surfaceTintColor: colorScheme.surfaceTint,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 24,
          fontWeight: FontWeight.w500,
          color: colorScheme.onSurface,
          letterSpacing: 0,
        ),
        iconTheme: IconThemeData(color: colorScheme.onSurfaceVariant, size: 24),
      ),

      // ── Cards (expressive — larger radius) ──────────────────────────────
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerHigh,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: colorScheme.surfaceTint,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(expressiveTokens.cardRadius),
        ),
      ),

      // ── NavigationBar ───────────────────────────────────────────────────
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        indicatorColor: colorScheme.secondaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant,
            letterSpacing: 0.5,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurfaceVariant,
            size: 24,
          );
        }),
        surfaceTintColor: colorScheme.surfaceTint,
        elevation: 0,
        height: 80,
      ),

      // ── FAB (expressive squircle) ───────────────────────────────────────
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(expressiveTokens.squircleRadius),
        ),
        extendedTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: colorScheme.onPrimaryContainer,
        ),
      ),

      // ── Dialogs ─────────────────────────────────────────────────────────
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerHigh,
        elevation: 6,
        surfaceTintColor: colorScheme.surfaceTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(expressiveTokens.dialogRadius),
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 24,
          fontWeight: FontWeight.w500,
          color: colorScheme.onSurface,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: colorScheme.onSurfaceVariant,
          height: 1.43,
        ),
      ),

      // ── Bottom Sheet ────────────────────────────────────────────────────
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        modalBackgroundColor: colorScheme.surfaceContainerLow,
        elevation: 0,
        surfaceTintColor: colorScheme.surfaceTint,
        modalElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
              top: Radius.circular(expressiveTokens.dialogRadius)),
        ),
        showDragHandle: true,
        dragHandleColor: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
      ),

      // ── BottomNavigationBar (legacy fallback) ───────────────────────────
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        selectedItemColor: colorScheme.onSecondaryContainer,
        unselectedItemColor: colorScheme.onSurfaceVariant,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.5,
        ),
      ),

      // ── Tabs ────────────────────────────────────────────────────────────
      tabBarTheme: TabBarThemeData(
        indicatorColor: colorScheme.primary,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: colorScheme.outlineVariant,
        dividerHeight: 1,
        labelColor: colorScheme.primary,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
      ),

      // ── Sliders ─────────────────────────────────────────────────────────
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: colorScheme.primary,
        inactiveTrackColor: colorScheme.secondaryContainer,
        thumbColor: colorScheme.primary,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12),
        overlayColor: colorScheme.primary.withValues(alpha: 0.12),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 24),
      ),

      // ── Checkbox ────────────────────────────────────────────────────────
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colorScheme.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(colorScheme.onPrimary),
        side: BorderSide(color: colorScheme.outline, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),

      // ── Switch ──────────────────────────────────────────────────────────
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colorScheme.primary;
          return colorScheme.surfaceContainerHighest;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.outline;
        }),
      ),

      // ── Popup / Dropdown menus ──────────────────────────────────────────
      popupMenuTheme: PopupMenuThemeData(
        color: colorScheme.surfaceContainerHigh,
        elevation: 2,
        surfaceTintColor: colorScheme.surfaceTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: colorScheme.onSurface,
          letterSpacing: 0.25,
        ),
      ),

      // ── SnackBar ────────────────────────────────────────────────────────
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: colorScheme.onInverseSurface,
        ),
        actionTextColor: colorScheme.inversePrimary,
        elevation: 6,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      // ── Buttons (expressive — rounded, not pill) ────────────────────────
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(expressiveTokens.buttonRadius),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 40),
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(expressiveTokens.buttonRadius),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 40),
          side: BorderSide(color: colorScheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(expressiveTokens.buttonRadius),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(64, 40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(expressiveTokens.buttonRadius),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(expressiveTokens.buttonRadius),
          ),
        ),
      ),

      // ── List Tiles ──────────────────────────────────────────────────────
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: colorScheme.onSurface,
          letterSpacing: 0.15,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: colorScheme.onSurfaceVariant,
          letterSpacing: 0.25,
        ),
        leadingAndTrailingTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: colorScheme.onSurfaceVariant,
          letterSpacing: 0.5,
        ),
        iconColor: colorScheme.onSurfaceVariant,
        tileColor: Colors.transparent,
      ),

      // ── Divider ─────────────────────────────────────────────────────────
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),

      // ── Input Decoration ────────────────────────────────────────────────
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          color: colorScheme.onSurfaceVariant,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),

      // ── Chip ────────────────────────────────────────────────────────────
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        selectedColor: colorScheme.secondaryContainer,
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colorScheme.outline),
        ),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
      ),

      // ── Page Transitions (springy expressive motion) ────────────────────
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _ExpressivePageTransitionsBuilder(),
          TargetPlatform.iOS: _ExpressivePageTransitionsBuilder(),
        },
      ),

      // ── ThemeExtensions ─────────────────────────────────────────────────
      extensions: [
        materialTokens,
        expressiveTokens,
      ],
    );
  }

  /// Expressive type scale using Google Sans with larger, higher-contrast display sizes.
  static TextTheme _buildTextTheme(Color onSurface) {
    TextStyle style(double size, FontWeight weight, double tracking,
            {double height = 1.0}) =>
        TextStyle(
          fontFamily: googleSansFamily,
          fontSize: size,
          fontWeight: weight,
          letterSpacing: tracking,
          color: onSurface,
          height: height,
        );

    final base = TextTheme(
      // Display — larger and bolder for expressive impact
      displayLarge: style(64, FontWeight.w500, -0.5, height: 1.10),
      displayMedium: style(52, FontWeight.w500, -0.25, height: 1.14),
      displaySmall: style(44, FontWeight.w500, 0, height: 1.18),
      // Headline
      headlineLarge: style(40, FontWeight.w500, 0, height: 1.22),
      headlineMedium: style(34, FontWeight.w500, 0, height: 1.26),
      headlineSmall: style(28, FontWeight.w500, 0, height: 1.30),
      // Title
      titleLarge: style(24, FontWeight.w500, 0, height: 1.27),
      titleMedium: style(18, FontWeight.w500, 0.15, height: 1.50),
      titleSmall: style(15, FontWeight.w600, 0.1, height: 1.43),
      // Body
      bodyLarge: style(17, FontWeight.w400, 0.5, height: 1.50),
      bodyMedium: style(15, FontWeight.w400, 0.25, height: 1.43),
      bodySmall: style(13, FontWeight.w400, 0.4, height: 1.33),
      // Label
      labelLarge: style(15, FontWeight.w500, 0.1, height: 1.43),
      labelMedium: style(13, FontWeight.w500, 0.5, height: 1.33),
      labelSmall: style(12, FontWeight.w600, 0.5, height: 1.45),
    );

    try {
      return GoogleFonts.googleSansTextTheme(base);
    } catch (_) {
      return base;
    }
  }
}

/// Expressive page transition: slide + fade with a springy overshoot curve.
class _ExpressivePageTransitionsBuilder extends PageTransitionsBuilder {
  const _ExpressivePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Slight overshoot gives the springy, expressive feel.
    const springCurve = Curves.easeOutBack;

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0.06, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: animation,
        curve: springCurve,
        reverseCurve: Curves.easeInCubic,
      )),
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
          CurvedAnimation(
            parent: animation,
            curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
          ),
        ),
        child: child,
      ),
    );
  }
}
