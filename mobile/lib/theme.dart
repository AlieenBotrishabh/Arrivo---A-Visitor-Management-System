import 'package:material_ui/material_ui.dart';

import 'widgets/motion.dart';

/// Brand and status colours (the same palette as the website).
class AppColors {
  static const primary = Color(0xFF4F46E5);
  static const violet = Color(0xFF7C3AED);
  static const navy = Color(0xFF1E1B4B);

  static const background = Color(0xFFF5F6FA);
  static const surface = Colors.white;
  static const border = Color(0xFFE5E7EF);
  static const text = Color(0xFF1C2030);
  static const muted = Color(0xFF6B7185);

  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFD97706);
  static const orange = Color(0xFFEA580C);
  static const danger = Color(0xFFDC2626);
  static const info = Color(0xFF0284C7);

  static const primarySoft = Color(0xFFEEF0FF);
  static const successSoft = Color(0xFFE8F7EE);
  static const warningSoft = Color(0xFFFFF6E0);
  static const orangeSoft = Color(0xFFFFEDD9);
  static const dangerSoft = Color(0xFFFDECEC);
  static const infoSoft = Color(0xFFE5F4FC);
  static const greySoft = Color(0xFFF0F1F5);

  static const headerGradient = LinearGradient(
    colors: [navy, primary, violet],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Text colour and background colour for a visit status.
  static (Color, Color) status(String status) => switch (status) {
        'APPROVED' => (primary, primarySoft),
        'PENDING_APPROVAL' => (warning, warningSoft),
        'REJECTED' => (danger, dangerSoft),
        'CHECKED_IN' || 'REGISTERED' => (info, infoSoft),
        'ESCALATED' => (Colors.white, orange),
        'WITH_HOST' => (success, successSoft),
        'CHECKED_OUT' => (text, Color(0xFFE9EAEF)),
        _ => (muted, greySoft),
      };
}

/// Compact button styles for actions inside cards.
class AppButtons {
  static final small = FilledButton.styleFrom(
    minimumSize: const Size(0, 38),
    padding: const EdgeInsets.symmetric(horizontal: 14),
    visualDensity: VisualDensity.compact,
    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
  );

  static final smallSuccess = small.copyWith(
    backgroundColor: const WidgetStatePropertyAll(AppColors.success),
  );

  static final success = FilledButton.styleFrom(backgroundColor: AppColors.success);

  static final danger = OutlinedButton.styleFrom(
    foregroundColor: AppColors.danger,
    side: const BorderSide(color: Color(0xFFF3C4C4)),
  );
}

ThemeData buildTheme() {
  final radius = BorderRadius.circular(12);
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: color, width: width));

  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary, primary: AppColors.primary),
    scaffoldBackgroundColor: AppColors.background,
    // Every new screen fades in while sliding up a little.
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeSlidePageTransitions(),
      TargetPlatform.iOS: FadeSlidePageTransitions(),
    }),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(color: AppColors.text, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(AppColors.border),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.primary, 1.6),
      labelStyle: const TextStyle(color: AppColors.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, space: 1, thickness: 1),
  );
}
