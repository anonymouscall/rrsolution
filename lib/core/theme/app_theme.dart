import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  const AppColors._();

  static const Color background = Color(0xFFFAFAFA);
  static const Color surface = Color(0xFFFAFAFA);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceLowest = Color(0xFFFFFFFF);
  static const Color surfaceLow = Color(0xFFF4F4F5);
  static const Color surfaceContainer = Color(0xFFEFEFEF);
  static const Color surfaceHigh = Color(0xFFE4E4E7);
  static const Color surfaceHighest = Color(0xFFD4D4D8);

  static const Color primary = Color(0xFFB91C1C);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFFFEE2E2);
  static const Color onPrimaryContainer = Color(0xFF7F1D1D);

  static const Color secondary = Color(0xFF1F2937);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFF3F4F6);
  static const Color onSecondaryContainer = Color(0xFF111827);

  static const Color tertiary = Color(0xFF0F766E);
  static const Color onTertiary = Color(0xFFFFFFFF);
  static const Color tertiaryContainer = Color(0xFFCCFBF1);
  static const Color onTertiaryContainer = Color(0xFF134E4A);

  static const Color success = Color(0xFF15803D);
  static const Color warning = Color(0xFFB45309);
  static const Color error = Color(0xFFBA1A1A);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);

  static const Color onSurface = Color(0xFF18181B);
  static const Color onSurfaceVariant = Color(0xFF52525B);
  static const Color outline = Color(0xFF71717A);
  static const Color outlineVariant = Color(0xFFE4E4E7);

  static const Color inverseSurface = Color(0xFF18181B);
  static const Color inverseOnSurface = Color(0xFFFAFAFA);
  static const Color inversePrimary = Color(0xFFFCA5A5);
}

class AppRadii {
  const AppRadii._();

  static const double sm = 8;
  static const double card = 12;
  static const double md = 14;
  static const double lg = 20;
  static const double pill = 9999;
}

class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double section = 28;
  static const double pageMargin = 16;
}

class AppTheme {
  const AppTheme._();

  static TextStyle _safeGoogleFont(
    TextStyle Function({TextStyle? textStyle}) loader, {
    required String fallbackFamily,
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    double letterSpacing = 0,
    Color color = AppColors.onSurface,
    List<FontFeature>? fontFeatures,
  }) {
    final base = TextStyle(
      fontFamily: fallbackFamily,
      fontFamilyFallback: const <String>[
        '.SF Pro Text',
        '.SF Pro Display',
        'SF Pro Text',
        'Helvetica Neue',
        'Roboto',
        'sans-serif',
      ],
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height / fontSize,
      letterSpacing: letterSpacing,
      color: color,
      fontFeatures: fontFeatures,
    );
    try {
      return loader(textStyle: base);
    } catch (_) {
      return base;
    }
  }

  /// iOS / SF Pro–style display headline using Inter with tight tracking.
  static TextStyle displayHeadline({
    double fontSize = 22,
    double lineHeight = 28,
    double letterSpacing = -0.45,
    FontWeight fontWeight = FontWeight.w700,
    Color color = AppColors.onSurface,
  }) {
    return _safeGoogleFont(
      GoogleFonts.inter,
      fallbackFamily: 'Inter',
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: lineHeight,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  /// iOS / SF Pro–style body font using Inter with optical tracking.
  static TextStyle bodyStyle({
    double fontSize = 15,
    double lineHeight = 21,
    double letterSpacing = -0.15,
    FontWeight fontWeight = FontWeight.w400,
    Color color = AppColors.onSurface,
    List<FontFeature>? fontFeatures,
  }) {
    return _safeGoogleFont(
      GoogleFonts.inter,
      fallbackFamily: 'Inter',
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: lineHeight,
      letterSpacing: letterSpacing,
      color: color,
      fontFeatures: fontFeatures,
    );
  }

  /// Crisp tabular numeral / code style inspired by SF Mono / iOS prices.
  static TextStyle monoStyle({
    double fontSize = 12,
    double lineHeight = 16,
    FontWeight fontWeight = FontWeight.w600,
    Color color = AppColors.onSurface,
  }) {
    return _safeGoogleFont(
      GoogleFonts.inter,
      fallbackFamily: 'Inter',
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: lineHeight,
      letterSpacing: -0.2,
      color: color,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  static TextTheme buildTextTheme() {
    return TextTheme(
      displaySmall: displayHeadline(
        fontSize: 30,
        lineHeight: 36,
        letterSpacing: -0.7,
        fontWeight: FontWeight.w700,
      ),
      headlineMedium: displayHeadline(
        fontSize: 22,
        lineHeight: 28,
        letterSpacing: -0.45,
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: displayHeadline(
        fontSize: 18,
        lineHeight: 23,
        letterSpacing: -0.35,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: bodyStyle(
        fontSize: 16,
        lineHeight: 21,
        letterSpacing: -0.2,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: bodyStyle(
        fontSize: 14,
        lineHeight: 19,
        letterSpacing: -0.15,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: bodyStyle(
        fontSize: 15,
        lineHeight: 21,
        letterSpacing: -0.15,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: bodyStyle(
        fontSize: 14,
        lineHeight: 20,
        letterSpacing: -0.1,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: bodyStyle(
        fontSize: 12.5,
        lineHeight: 17,
        letterSpacing: -0.05,
        color: AppColors.onSurfaceVariant,
      ),
      labelLarge: bodyStyle(
        fontSize: 15,
        lineHeight: 20,
        letterSpacing: -0.15,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: bodyStyle(
        fontSize: 12.5,
        lineHeight: 16,
        letterSpacing: -0.05,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: bodyStyle(
        fontSize: 11,
        lineHeight: 14,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w600,
        color: AppColors.onSurfaceVariant,
      ),
    );
  }

  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.primaryContainer,
      onPrimaryContainer: AppColors.onPrimaryContainer,
      secondary: AppColors.secondary,
      onSecondary: AppColors.onSecondary,
      secondaryContainer: AppColors.secondaryContainer,
      onSecondaryContainer: AppColors.onSecondaryContainer,
      tertiary: AppColors.tertiary,
      onTertiary: AppColors.onTertiary,
      tertiaryContainer: AppColors.tertiaryContainer,
      onTertiaryContainer: AppColors.onTertiaryContainer,
      error: AppColors.error,
      onError: AppColors.onError,
      errorContainer: AppColors.errorContainer,
      onErrorContainer: AppColors.onErrorContainer,
      surface: AppColors.surface,
      onSurface: AppColors.onSurface,
      surfaceContainerLowest: AppColors.surfaceLowest,
      surfaceContainerLow: AppColors.surfaceLow,
      surfaceContainer: AppColors.surfaceContainer,
      surfaceContainerHigh: AppColors.surfaceHigh,
      surfaceContainerHighest: AppColors.surfaceHighest,
      onSurfaceVariant: AppColors.onSurfaceVariant,
      outline: AppColors.outline,
      outlineVariant: AppColors.outlineVariant,
      inverseSurface: AppColors.inverseSurface,
      onInverseSurface: AppColors.inverseOnSurface,
      inversePrimary: AppColors.inversePrimary,
    );

    final textTheme = buildTextTheme();

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      textTheme: textTheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      dividerTheme: const DividerThemeData(
        color: AppColors.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surfaceCard,
        foregroundColor: AppColors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: displayHeadline(
          fontSize: 18,
          lineHeight: 23,
          letterSpacing: -0.35,
          fontWeight: FontWeight.w600,
        ),
        shape: const Border(
          bottom: BorderSide(color: AppColors.outlineVariant, width: 0.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceCard,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: const BorderSide(color: AppColors.outlineVariant, width: 1),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.lg),
          ),
          side: BorderSide(color: AppColors.outlineVariant, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: const BorderSide(color: AppColors.outlineVariant, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        indicatorColor: AppColors.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return bodyStyle(
            fontSize: 12,
            lineHeight: 14,
            letterSpacing: 0.3,
            fontWeight: FontWeight.w600,
            color: isSelected ? AppColors.primary : AppColors.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected ? AppColors.primary : AppColors.onSurfaceVariant,
            size: 22,
          );
        }),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surfaceCard,
          foregroundColor: AppColors.onSurface,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          side: const BorderSide(color: AppColors.outlineVariant, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceCard,
        selectedColor: AppColors.secondary,
        side: const BorderSide(color: AppColors.outlineVariant, width: 1),
        shape: const StadiumBorder(),
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          borderSide: const BorderSide(color: AppColors.outlineVariant, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          borderSide: const BorderSide(color: AppColors.outlineVariant, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          borderSide: const BorderSide(color: AppColors.secondary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          borderSide: const BorderSide(color: AppColors.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.onSurfaceVariant,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.secondary,
        contentTextStyle: bodyStyle(
          fontSize: 13,
          lineHeight: 18,
          fontWeight: FontWeight.w500,
          color: AppColors.onSecondary,
        ),
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
      ),
    );
  }
}
