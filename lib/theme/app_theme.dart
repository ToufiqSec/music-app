import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';
import 'app_radii.dart';

/// Central ThemeData assembly for SWARVA (White, Sky-Blue & Black premium theme).
class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.bgBase,
      primaryColor: AppColors.primary,
      canvasColor: AppColors.bgDeep,
      cardColor: AppColors.surface1,
      dividerColor: AppColors.cardBorder,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        titleTextStyle: AppTextStyles.screenTitle,
        iconTheme: const IconThemeData(color: AppColors.iconActive, size: 24),
      ),
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.primarySoft,
        surface: AppColors.surface1,
        surfaceContainerHighest: AppColors.surface2,
        error: AppColors.error,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColors.textPrimary,
      ),
      textTheme: TextTheme(
        displayLarge: AppTextStyles.displayTitle,
        titleLarge: AppTextStyles.screenTitle,
        titleMedium: AppTextStyles.sectionTitle,
        titleSmall: AppTextStyles.cardTitle,
        bodyMedium: AppTextStyles.body,
        bodySmall: AppTextStyles.subtitle,
        labelLarge: AppTextStyles.buttonLabel,
        labelSmall: AppTextStyles.meta,
      ),
      iconTheme: const IconThemeData(
        color: AppColors.iconIdle,
        size: 24,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.swarvaBlack,
        contentTextStyle: AppTextStyles.bodySmall.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderMedium),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface1,
        titleTextStyle: AppTextStyles.h3,
        contentTextStyle: AppTextStyles.bodySmall,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderLarge),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: AppRadii.rXL),
        ),
      ),
    );
  }

  /// Kept as an alias so any legacy reference continues to compile cleanly.
  static ThemeData get darkTheme => lightTheme;
}
