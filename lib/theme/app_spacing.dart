import 'package:flutter/material.dart';

/// Single source of truth for spacing and adaptive card sizing across SWARVA.
///
/// Core scale: **8, 12, 16, 24**
/// - Screen horizontal padding: [screenHorizontal] (16)
/// - Heading to content gap: [sectionTitleToContent] (12)
/// - Between sections gap: [sectionSpacing] (24)
class AppSpacing {
  AppSpacing._();

  // Core 4-step spacing scale (8, 12, 16, 24)
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;

  // Legacy numeric aliases kept for backwards compatibility
  static const double s4 = 4.0;
  static const double s8 = sm;
  static const double s12 = md;
  static const double s16 = lg;
  static const double s20 = lg;
  static const double s24 = xl;
  static const double s32 = 32.0;
  static const double s40 = 40.0;
  static const double s56 = 56.0;

  static const double x4 = s4;
  static const double x8 = sm;
  static const double x12 = md;
  static const double x16 = lg;
  static const double x20 = lg;
  static const double x24 = xl;
  static const double x32 = s32;
  static const double x40 = s40;
  static const double x56 = s56;

  // Semantic spacing tokens
  static const double screenHorizontal = lg; // 16
  static const double sectionTitleToContent = md; // 12
  static const double sectionSpacing = xl; // 24
  static const double cardGap = md; // 12
  static const double listGap = sm; // 8

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: screenHorizontal,
  );

  /// Responsive horizontal carousel card width tailored for small (320-360px)
  /// and large (412px+) phones without clipping or overcrowding.
  static double adaptiveCardWidth(double screenWidth) {
    final safeWidth =
        screenWidth.isFinite && screenWidth > 0 ? screenWidth : 360.0;
    return (safeWidth * 0.39).clamp(136.0, 180.0);
  }

  /// Responsive cover-card height keeping balanced portrait proportion.
  static double adaptiveCardHeight(double cardWidth) {
    return (cardWidth * 1.18).clamp(160.0, 212.0);
  }
}
