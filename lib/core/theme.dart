import 'package:flutter/material.dart';
import 'motion.dart';

/// Semantic colors that aren't part of [ColorScheme] (placeholders, skeleton,
/// success/warning states). Screens read these through [AppColors.of].
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color imagePlaceholder;
  final Color onImagePlaceholder;
  final Color skeletonBase;
  final Color skeletonHighlight;
  final Color success;
  final Color warning;

  const AppColors({
    required this.imagePlaceholder,
    required this.onImagePlaceholder,
    required this.skeletonBase,
    required this.skeletonHighlight,
    required this.success,
    required this.warning,
  });

  static const light = AppColors(
    imagePlaceholder: Color(0xFFE2E8F0),
    onImagePlaceholder: Color(0xFF94A3B8),
    skeletonBase: Color(0xFFE2E8F0),
    skeletonHighlight: Color(0xFFF1F5F9),
    success: Color(0xFF16A34A),
    warning: Color(0xFFD97706),
  );

  static const dark = AppColors(
    imagePlaceholder: Color(0xFF1E293B),
    onImagePlaceholder: Color(0xFF64748B),
    skeletonBase: Color(0xFF1E293B),
    skeletonHighlight: Color(0xFF334155),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  @override
  AppColors copyWith({
    Color? imagePlaceholder,
    Color? onImagePlaceholder,
    Color? skeletonBase,
    Color? skeletonHighlight,
    Color? success,
    Color? warning,
  }) =>
      AppColors(
        imagePlaceholder: imagePlaceholder ?? this.imagePlaceholder,
        onImagePlaceholder: onImagePlaceholder ?? this.onImagePlaceholder,
        skeletonBase: skeletonBase ?? this.skeletonBase,
        skeletonHighlight: skeletonHighlight ?? this.skeletonHighlight,
        success: success ?? this.success,
        warning: warning ?? this.warning,
      );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      imagePlaceholder: Color.lerp(imagePlaceholder, other.imagePlaceholder, t)!,
      onImagePlaceholder: Color.lerp(onImagePlaceholder, other.onImagePlaceholder, t)!,
      skeletonBase: Color.lerp(skeletonBase, other.skeletonBase, t)!,
      skeletonHighlight: Color.lerp(skeletonHighlight, other.skeletonHighlight, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}

class AppTheme {
  static const primary = Color(0xFF4F46E5);
  static const secondary = Color(0xFF06B6D4);
  static const surface = Color(0xFFF8FAFC);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF475569);

  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: primary, brightness: brightness).copyWith(
      primary: isDark ? const Color(0xFFA5B4FC) : primary,
      secondary: isDark ? const Color(0xFF67E8F9) : secondary,
    );

    final scaffold = isDark ? const Color(0xFF0B1120) : surface;
    final cardColor = isDark ? const Color(0xFF141C2B) : Colors.white;
    final fieldFill = isDark ? const Color(0xFF1B2436) : Colors.white;
    final onSurface = isDark ? const Color(0xFFE2E8F0) : ink;
    final mutedText = isDark ? const Color(0xFF94A3B8) : muted;
    final border = isDark ? const Color(0xFF243047) : Colors.transparent;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      cardColor: cardColor,
      extensions: [isDark ? AppColors.dark : AppColors.light],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.iOS: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.linux: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.macOS: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.windows: FadeSlidePageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: Colors.transparent,
        foregroundColor: onSurface,
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: isDark ? 0 : 2,
        shadowColor: isDark ? Colors.transparent : ink.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        hintStyle: TextStyle(color: mutedText.withValues(alpha: 0.7)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        selectedColor: scheme.primary.withValues(alpha: isDark ? 0.25 : 0.15),
        labelStyle: TextStyle(fontWeight: FontWeight.w500, color: onSurface),
        side: BorderSide.none,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: isDark ? const Color(0xFFE2E8F0) : ink,
        contentTextStyle: TextStyle(color: isDark ? ink : Colors.white),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardColor,
        showDragHandle: true,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      listTileTheme: ListTileThemeData(iconColor: scheme.onSurfaceVariant),
      textTheme: TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w700, color: onSurface),
        titleLarge: TextStyle(fontWeight: FontWeight.w600, color: onSurface),
        bodyMedium: TextStyle(color: mutedText),
      ),
    );
  }
}
