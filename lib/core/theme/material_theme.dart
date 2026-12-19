import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Material Design 3 (Material You) Theme for myMusic
//
// Seed colour: Deep Purple (#6750A4) — the canonical MD3 baseline.
// Full tonal palette is derived from the seed via ColorScheme.fromSeed().
// Spring-based motion is approximated with Emphasized easing for web-parity.
// All shape tokens follow the MD3 spec corner radii.
// ─────────────────────────────────────────────────────────────────────────────

/// MD3 ThemeExtension carrying semantic design tokens for Material You widgets.
class MaterialThemeTokens extends ThemeExtension<MaterialThemeTokens> {
  final Color seedColor;
  final bool isDark;

  // Shape corner radii (MD3 spec)
  final double cornerExtraSmall; //  4 dp — chips, snackbars
  final double cornerSmall;      //  8 dp — text fields, menus
  final double cornerMedium;     // 12 dp — cards
  final double cornerLarge;      // 16 dp — FABs, nav drawer
  final double cornerExtraLarge; // 28 dp — dialogs, bottom sheets
  final double cornerFull;       // 9999  — buttons, chips

  // Tonal elevation colours for containers
  final Color surfaceContainerLowest;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color surfaceContainerHighest;

  const MaterialThemeTokens({
    required this.seedColor,
    required this.isDark,
    this.cornerExtraSmall = 4.0,
    this.cornerSmall = 8.0,
    this.cornerMedium = 12.0,
    this.cornerLarge = 16.0,
    this.cornerExtraLarge = 28.0,
    this.cornerFull = 9999.0,
    required this.surfaceContainerLowest,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
  });

  BorderRadius get radiusExtraSmall => BorderRadius.circular(cornerExtraSmall);
  BorderRadius get radiusSmall      => BorderRadius.circular(cornerSmall);
  BorderRadius get radiusMedium     => BorderRadius.circular(cornerMedium);
  BorderRadius get radiusLarge      => BorderRadius.circular(cornerLarge);
  BorderRadius get radiusExtraLarge => BorderRadius.circular(cornerExtraLarge);
  BorderRadius get radiusFull       => BorderRadius.circular(cornerFull);

  @override
  MaterialThemeTokens copyWith({
    Color? seedColor,
    bool? isDark,
    double? cornerExtraSmall,
    double? cornerSmall,
    double? cornerMedium,
    double? cornerLarge,
    double? cornerExtraLarge,
    double? cornerFull,
    Color? surfaceContainerLowest,
    Color? surfaceContainerLow,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? surfaceContainerHighest,
  }) {
    return MaterialThemeTokens(
      seedColor: seedColor ?? this.seedColor,
      isDark: isDark ?? this.isDark,
      cornerExtraSmall: cornerExtraSmall ?? this.cornerExtraSmall,
      cornerSmall: cornerSmall ?? this.cornerSmall,
      cornerMedium: cornerMedium ?? this.cornerMedium,
      cornerLarge: cornerLarge ?? this.cornerLarge,
      cornerExtraLarge: cornerExtraLarge ?? this.cornerExtraLarge,
      cornerFull: cornerFull ?? this.cornerFull,
      surfaceContainerLowest: surfaceContainerLowest ?? this.surfaceContainerLowest,
      surfaceContainerLow: surfaceContainerLow ?? this.surfaceContainerLow,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
      surfaceContainerHighest: surfaceContainerHighest ?? this.surfaceContainerHighest,
    );
  }

  @override
  MaterialThemeTokens lerp(ThemeExtension<MaterialThemeTokens>? other, double t) {
    if (other is! MaterialThemeTokens) return this;
    return MaterialThemeTokens(
      seedColor: Color.lerp(seedColor, other.seedColor, t)!,
      isDark: other.isDark,
      cornerExtraSmall: cornerExtraSmall,
      cornerSmall: cornerSmall,
      cornerMedium: cornerMedium,
      cornerLarge: cornerLarge,
      cornerExtraLarge: cornerExtraLarge,
      cornerFull: cornerFull,
      surfaceContainerLowest: Color.lerp(surfaceContainerLowest, other.surfaceContainerLowest, t)!,
      surfaceContainerLow: Color.lerp(surfaceContainerLow, other.surfaceContainerLow, t)!,
      surfaceContainer: Color.lerp(surfaceContainer, other.surfaceContainer, t)!,
      surfaceContainerHigh: Color.lerp(surfaceContainerHigh, other.surfaceContainerHigh, t)!,
      surfaceContainerHighest: Color.lerp(surfaceContainerHighest, other.surfaceContainerHighest, t)!,
    );
  }
}

/// BuildContext extension for easy access to MD3 tokens.
extension MaterialThemeContext on BuildContext {
  bool get isMd3 => Theme.of(this).extension<MaterialThemeTokens>() != null;
  MaterialThemeTokens? get maybeMd3 => Theme.of(this).extension<MaterialThemeTokens>();
  MaterialThemeTokens get md3 => Theme.of(this).extension<MaterialThemeTokens>()!;
}

/// Builds the complete Material Design 3 ThemeData.
class MaterialMusicTheme {
  MaterialMusicTheme._();

  /// MD3 seed colour — Deep Purple (canonical M3 baseline)
  static const Color _seedColor = Color(0xFF6750A4);

  /// Emphasized easing (MD3 spec) — 500ms standard transitions
  static const Curve emphasizedCurve = Cubic(0.2, 0.0, 0.0, 1.0);

  static ThemeData lightTheme({String? fontFamily}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      fontFamily: fontFamily ?? GoogleFonts.googleSans().fontFamily ?? 'Google Sans',
      isDark: false,
      // MD3 light tonal surface containers (approximate)
      surfaceContainerLowest: const Color(0xFFFFFBFF),
      surfaceContainerLow:    const Color(0xFFF7F2FA),
      surfaceContainer:       const Color(0xFFF3EDF7),
      surfaceContainerHigh:   const Color(0xFFECE6F0),
      surfaceContainerHighest: const Color(0xFFE6E0E9),
    );
  }

  static ThemeData darkTheme({String? fontFamily}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.dark,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      fontFamily: fontFamily ?? GoogleFonts.googleSans().fontFamily ?? 'Google Sans',
      isDark: true,
      // MD3 dark tonal surface containers (approximate)
      surfaceContainerLowest: const Color(0xFF0F0D13),
      surfaceContainerLow:    const Color(0xFF1D1B20),
      surfaceContainer:       const Color(0xFF211F26),
      surfaceContainerHigh:   const Color(0xFF2B2930),
      surfaceContainerHighest: const Color(0xFF36343B),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required String fontFamily,
    required bool isDark,
    required Color surfaceContainerLowest,
    required Color surfaceContainerLow,
    required Color surfaceContainer,
    required Color surfaceContainerHigh,
    required Color surfaceContainerHighest,
  }) {
    final textTheme = _buildTextTheme(colorScheme.onSurface, fontFamily);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      brightness: colorScheme.brightness,
      fontFamily: fontFamily,
      textTheme: textTheme,

      scaffoldBackgroundColor: colorScheme.surface,
      canvasColor: colorScheme.surface,
      cardColor: surfaceContainerHigh,

      // ── Splash / Ripple (MD3 uses state layer ripples) ──────────────────
      splashFactory: InkRipple.splashFactory,
      highlightColor: colorScheme.primary.withValues(alpha: 0.08),

      // ── AppBar (MD3 Center-aligned small) ───────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceContainer,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 3,
        surfaceTintColor: colorScheme.surfaceTint,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 22,
          fontWeight: FontWeight.w400,
          color: colorScheme.onSurface,
          letterSpacing: 0,
        ),
        iconTheme: IconThemeData(color: colorScheme.onSurfaceVariant, size: 24),
      ),

      // ── Cards (MD3 outlined / filled / elevated) ─────────────────────────
      cardTheme: CardThemeData(
        color: surfaceContainerHigh,
        elevation: 1,
        shadowColor: Colors.transparent,
        surfaceTintColor: colorScheme.surfaceTint,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12), // MD3 medium = 12dp
        ),
      ),

      // ── NavigationBar (MD3 bottom nav) ───────────────────────────────────
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceContainer,
        indicatorColor: colorScheme.secondaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
            letterSpacing: 0.5,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected ? colorScheme.onSecondaryContainer : colorScheme.onSurfaceVariant,
            size: 24,
          );
        }),
        surfaceTintColor: colorScheme.surfaceTint,
        elevation: 3,
        height: 80,
      ),

      // ── Dialogs ──────────────────────────────────────────────────────────
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceContainerHigh,
        elevation: 6,
        surfaceTintColor: colorScheme.surfaceTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28), // MD3 extra-large = 28dp
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 24,
          fontWeight: FontWeight.w400,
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

      // ── Bottom Sheet ─────────────────────────────────────────────────────
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaceContainerLow,
        modalBackgroundColor: surfaceContainerLow,
        elevation: 1,
        surfaceTintColor: colorScheme.surfaceTint,
        modalElevation: 1,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        showDragHandle: true,
        dragHandleColor: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
      ),

      // ── BottomNavigationBar (legacy, fallback) ──────────────────────────
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surfaceContainer,
        selectedItemColor: colorScheme.onSecondaryContainer,
        unselectedItemColor: colorScheme.onSurfaceVariant,
        elevation: 3,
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

      // ── Tabs ─────────────────────────────────────────────────────────────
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

      // ── Sliders ──────────────────────────────────────────────────────────
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: colorScheme.primary,
        inactiveTrackColor: colorScheme.secondaryContainer,
        thumbColor: colorScheme.primary,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        overlayColor: colorScheme.primary.withValues(alpha: 0.12),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
      ),

      // ── Checkbox ─────────────────────────────────────────────────────────
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colorScheme.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(colorScheme.onPrimary),
        side: BorderSide(color: colorScheme.outline, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
      ),

      // ── Switch ────────────────────────────────────────────────────────────
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colorScheme.primary;
          return colorScheme.surfaceContainerHighest;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colorScheme.onPrimary;
          return colorScheme.outline;
        }),
      ),

      // ── Popup / Dropdown menus ────────────────────────────────────────────
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceContainerHigh,
        elevation: 2,
        surfaceTintColor: colorScheme.surfaceTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4), // MD3 extra-small = 4dp
        ),
        textStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: colorScheme.onSurface,
          letterSpacing: 0.25,
        ),
      ),

      // ── SnackBar ──────────────────────────────────────────────────────────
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
          borderRadius: BorderRadius.circular(4),
        ),
      ),

      // ── Filled Buttons ────────────────────────────────────────────────────
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),

      // ── Elevated Buttons ──────────────────────────────────────────────────
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 40),
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),

      // ── Outlined Buttons ──────────────────────────────────────────────────
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 40),
          side: BorderSide(color: colorScheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),

      // ── Text Buttons ──────────────────────────────────────────────────────
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(64, 40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),

      // ── Icon Buttons ──────────────────────────────────────────────────────
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
        ),
      ),

      // ── List Tiles ────────────────────────────────────────────────────────
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 8,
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

      // ── Divider ───────────────────────────────────────────────────────────
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),

      // ── Input Decoration ──────────────────────────────────────────────────
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          color: colorScheme.onSurfaceVariant,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),

      // ── Chip ──────────────────────────────────────────────────────────────
      chipTheme: ChipThemeData(
        backgroundColor: surfaceContainerLow,
        selectedColor: colorScheme.secondaryContainer,
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8), // MD3 small = 8dp for chips
          side: BorderSide(color: colorScheme.outline),
        ),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
      ),

      // ── Page Transitions (MD3 Emphasized easing) ─────────────────────────
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _Md3PageTransitionsBuilder(),
          TargetPlatform.iOS: _Md3PageTransitionsBuilder(),
        },
      ),

      // ── ThemeExtension ────────────────────────────────────────────────────
      extensions: [
        MaterialThemeTokens(
          seedColor: _seedColor,
          isDark: isDark,
          surfaceContainerLowest: surfaceContainerLowest,
          surfaceContainerLow: surfaceContainerLow,
          surfaceContainer: surfaceContainer,
          surfaceContainerHigh: surfaceContainerHigh,
          surfaceContainerHighest: surfaceContainerHighest,
        ),
      ],
    );
  }

  /// MD3 type scale using Google Sans (default) or user-supplied font.
  static TextTheme _buildTextTheme(Color onSurface, String fontFamily) {
    TextStyle style(double size, FontWeight weight, double tracking, {double height = 1.0}) =>
        TextStyle(
          fontFamily: fontFamily,
          fontSize: size,
          fontWeight: weight,
          letterSpacing: tracking,
          color: onSurface,
          height: height,
        );

    final base = TextTheme(
      // Display
      displayLarge:  style(57, FontWeight.w400, -0.25, height: 1.12),
      displayMedium: style(45, FontWeight.w400, 0,    height: 1.16),
      displaySmall:  style(36, FontWeight.w400, 0,    height: 1.22),
      // Headline
      headlineLarge:  style(32, FontWeight.w400, 0,   height: 1.25),
      headlineMedium: style(28, FontWeight.w400, 0,   height: 1.29),
      headlineSmall:  style(24, FontWeight.w400, 0,   height: 1.33),
      // Title
      titleLarge:  style(22, FontWeight.w400, 0,    height: 1.27),
      titleMedium: style(16, FontWeight.w500, 0.15, height: 1.50),
      titleSmall:  style(14, FontWeight.w500, 0.1,  height: 1.43),
      // Body
      bodyLarge:  style(16, FontWeight.w400, 0.5,  height: 1.50),
      bodyMedium: style(14, FontWeight.w400, 0.25, height: 1.43),
      bodySmall:  style(12, FontWeight.w400, 0.4,  height: 1.33),
      // Label
      labelLarge:  style(14, FontWeight.w500, 0.1,  height: 1.43),
      labelMedium: style(12, FontWeight.w500, 0.5,  height: 1.33),
      labelSmall:  style(11, FontWeight.w500, 0.5,  height: 1.45),
    );

    try {
      return GoogleFonts.googleSansTextTheme(base);
    } catch (_) {
      return base;
    }
  }
}

/// Custom MD3-compliant page transition using Emphasized easing (cubic-bezier(0.2,0,0,1)).
class _Md3PageTransitionsBuilder extends PageTransitionsBuilder {
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    const emphasizedDecelerate = Cubic(0.05, 0.7, 0.1, 1.0);
    const emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0.05, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: animation,
        curve: emphasizedDecelerate,
        reverseCurve: emphasizedAccelerate,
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
