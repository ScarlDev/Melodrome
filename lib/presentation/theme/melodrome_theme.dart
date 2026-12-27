import 'package:material_ui/material_ui.dart';

/// Paleta y sistema de diseño oscuro inspirado en Spotify Desktop & Mobile.
abstract final class MelodromeColors {
  static const Color shellBackground = Color(0xFF070707);
  static const Color surface = Color(0xFF121212);
  static const Color card = Color(0xFF181818);
  static const Color cardHover = Color(0xFF242424);
  static const Color elevated = Color(0xFF282828);
  static const Color playerBar = Color(0xFF0B0B0B);
  static const Color border = Color(0xFF262626);

  static const Color accent = Color(0xFF1DB954);
  static const Color accentBright = Color(0xFF1ED760);
  static const Color danger = Color(0xFFE91429);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFB3B3B3);
  static const Color textMuted = Color(0xFF7A7A7A);
}

abstract final class MelodromeTheme {
  static const double desktopBreakpoint = 840.0;

  static ThemeData buildDarkTheme() {
    const scheme = ColorScheme.dark(
      primary: MelodromeColors.accent,
      onPrimary: Colors.black,
      secondary: MelodromeColors.accentBright,
      onSecondary: Colors.black,
      surface: MelodromeColors.surface,
      onSurface: MelodromeColors.textPrimary,
      error: MelodromeColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: MelodromeColors.shellBackground,
      splashFactory: InkSparkle.splashFactory,
      dividerColor: MelodromeColors.border,
      cardTheme: CardThemeData(
        color: MelodromeColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: MelodromeColors.elevated,
        contentTextStyle: const TextStyle(color: MelodromeColors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: MelodromeColors.textPrimary,
        inactiveTrackColor: Colors.white24,
        thumbColor: MelodromeColors.textPrimary,
        overlayColor: MelodromeColors.accent.withValues(alpha: 0.18),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MelodromeColors.cardHover,
        hintStyle: const TextStyle(color: MelodromeColors.textMuted),
        labelStyle: const TextStyle(color: MelodromeColors.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MelodromeColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: MelodromeColors.accent,
            width: 1.6,
          ),
        ),
      ),
    );
  }

  static String formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    if (totalSeconds <= 0) return '0:00';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    if (hours > 0) {
      final paddedMin = minutes.toString().padLeft(2, '0');
      return '$hours:$paddedMin:$seconds';
    }
    return '$minutes:$seconds';
  }
}
