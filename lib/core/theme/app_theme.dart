// lib/core/theme/app_theme.dart
import 'package:flutter/material.dart';

/// The game is a cloth board on a teal table. Table colours are used where
/// people play (home, game, results); cotton where they read or fill things in.
class AppColors {
  static const Color table = Color(0xFF0C4A50);
  static const Color tableDeep = Color(0xFF07343A);
  static const Color tableRaised = Color(0xFF17646C);
  static const Color cotton = Color(0xFFF2F5F0);
  static const Color cottonEdge = Color(0xFFD3DDD8);
  static const Color ink = Color(0xFF11292D);
  static const Color inkSoft = Color(0xFF4C6467);
  static const Color marigold = Color(0xFFFFA42B);
  static const Color marigoldDeep = Color(0xFFC96F00);

  // Pawn colours
  static const Color redPlayer = Color(0xFFD8283F);
  static const Color bluePlayer = Color(0xFF2768CE);
  static const Color yellowPlayer = Color(0xFFF5C518);
  static const Color greenPlayer = Color(0xFF2B9A4B);

  // Role names used across the app
  static const Color primary = Color(0xFF12707A);
  static const Color primaryLight = Color(0xFF5FA9B0);
  static const Color primaryDark = table;
  static const Color accent = marigold;
  static const Color accentLight = Color(0xFFFFC877);
  static const Color darkBg = table;
  static const Color darkSurface = tableDeep;
  static const Color darkCard = tableRaised;
  static const Color darkBorder = Color(0xFF2C7981);
  static const Color lightBg = cotton;
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFE3ECE7);
  static const Color lightBorder = cottonEdge;
  static const Color textLight = cotton;
  static const Color textDark = ink;
  static const Color textMuted = inkSoft;
  static const Color success = Color(0xFF1F8A43);
  static const Color warning = marigold;
  static const Color error = Color(0xFFC21F38);
  static const Color info = Color(0xFF2768CE);

  static Color lighten(Color c, double t) => Color.lerp(c, Colors.white, t)!;
  static Color darken(Color c, double t) => Color.lerp(c, Colors.black, t)!;
}

/// Yatra One carries titles and names of things; Mukta does everything else.
/// Both cover Devanagari and ship with the app, so text looks right offline.
class AppType {
  static TextStyle display({double fontSize = 28, Color? color, double? height}) =>
      TextStyle(
        fontFamily: 'YatraOne',
        fontSize: fontSize,
        color: color,
        height: height ?? 1.15,
      );

  static TextStyle body({
    double fontSize = 16,
    Color? color,
    FontWeight? fontWeight,
    double? letterSpacing, // accepted for older call sites; Mukta isn't tracked
    double? height,
    List<Shadow>? shadows,
    FontStyle? fontStyle,
  }) =>
      TextStyle(
        fontFamily: 'Mukta',
        fontSize: fontSize,
        color: color,
        fontWeight: fontWeight,
        height: height,
        shadows: shadows,
        fontStyle: fontStyle,
      );
}

class AppTheme {
  static ThemeData get theme {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: 'Mukta',
      scaffoldBackgroundColor: AppColors.cotton,
      cardColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.marigold,
        onSecondary: AppColors.ink,
        surface: Colors.white,
        onSurface: AppColors.ink,
        error: AppColors.error,
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme
          .apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.table,
        foregroundColor: AppColors.cotton,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppType.display(fontSize: 24, color: AppColors.cotton),
      ),
      // Buttons make the game's own click (see widgets/ui/tap.dart), which
      // follows the player's settings. This turns off Android's.
      iconButtonTheme: const IconButtonThemeData(style: ButtonStyle(enableFeedback: false)),
      textButtonTheme: const TextButtonThemeData(style: ButtonStyle(enableFeedback: false)),
      listTileTheme: const ListTileThemeData(enableFeedback: false),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.primary
                : const Color(0xFFA9B9B6)),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.cottonEdge, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.cotton,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: AppType.display(fontSize: 24, color: AppColors.ink),
        contentTextStyle: AppType.body(color: AppColors.inkSoft),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: AppType.body(color: AppColors.cotton),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
