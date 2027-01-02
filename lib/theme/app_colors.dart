import 'package:flutter/material.dart';

/// SWARVA Premium White, Sky-Blue & Black Design System.
/// Preserves legacy token names so all screens and widgets stay compatible.
class AppColors {
  // SWARVA Official Brand Colors (White, Sky-Blue & Black)
  static const Color swarvaBgDark = Color(0xFFF4F8FC); // Clean Ice-White Canvas
  static const Color swarvaBgLight = Color(0xFFFFFFFF);
  static const Color swarvaSky = Color(0xFF0EA5E9); // Vibrant Sky Blue
  static const Color swarvaSkyLight = Color(0xFF38BDF8); // Luminous Sky Blue
  static const Color swarvaSkyPale = Color(0xFFE0F2FE); // Soft Sky Tint
  static const Color swarvaSkyDeep = Color(0xFF0284C7); // Deep Sky Blue (AA contrast on white)
  static const Color swarvaBlack = Color(0xFF0B0F17); // Sleek Deep Black
  static const Color swarvaCoral = swarvaSky; // Unified accent alias
  static const Color swarvaPeach = swarvaSkyLight;
  static const Color swarvaPink = swarvaSky;
  static const Color swarvaViolet = swarvaSkyDeep;
  static const Color swarvaDeepPurple = swarvaBlack;
  static const Color swarvaOffWhite = swarvaBlack; // Ink alias for splash wordmark

  // Main Background & Canvas
  static const Color bgBase = Color(0xFFF4F8FC);
  static const Color backgroundLayer0 = bgBase;
  static const Color bgDeep = Color(0xFFF4F8FC);
  static const Color canvasLight = Color(0xFFFFFFFF);

  // Surfaces & Frosted White Glass Cards
  static const Color surface1 = Color(0xFFFFFFFF); // Pure White Card
  static const Color surface2 = Color(0xFFEAF3FC); // Soft Ice-Blue Pill / Input
  static const Color surface3 = Color(0xFFD6E8F8); // Elevated Ice-Blue Surface
  static const Color surfaceGlow = Color(0xFFBAE6FD);
  static const Color cardBg = surface1;

  // Brand Accents (Sky-Blue & Black)
  static const Color primary = Color(0xFF0EA5E9); // Sky Blue
  static const Color primarySoft = Color(0xFF0284C7); // Accessible Deep Sky Blue (4.6:1 w/ white)
  static const Color pinkAccent = Color(0xFF0EA5E9); // Unified Sky Blue alias
  static const Color deepPurple = Color(0xFF0284C7);
  static const Color softPurple = Color(0xFF0EA5E9);
  static const Color sunsetPink = Color(0xFF38BDF8);
  static const Color sunsetCoral = Color(0xFF0EA5E9);
  static const Color sunsetViolet = Color(0xFF0284C7);
  static const Color accentTeal = Color(0xFF0284C7);

  // Borders & Glass Highlights
  static const Color cardBorder = Color(0xFFD6E6F5);
  static const Color glassBorder = Color(0xCCFFFFFF);
  static const Color glassBorderHighlight = Color(0x660EA5E9);
  static const Color glassFill = Color(0xE8FFFFFF);

  // Text (Crisp Black & Cool Slate)
  static const Color textPrimary = Color(0xFF0B0F17);
  static const Color textSecondary = Color(0xFF526277);
  static const Color primaryText = textPrimary;
  static const Color secondaryText = textSecondary;
  static const Color textTertiary = Color(0xFF6B7C93);
  static const Color textMuted = Color(0xFF7D8FA6);
  static const Color textOnLight = Color(0xFF0B0F17);
  static const Color textOnDark = Color(0xFFFFFFFF);

  // Controls & Icons
  static const Color controlLight = Color(0xFF0B0F17); // Sleek black pill button
  static const Color controlLightIcon = Color(0xFFFFFFFF);
  static const Color iconIdle = Color(0xFF475569);
  static const Color iconActive = Color(0xFF0B0F17);
  static const Color iconDisabled = Color(0xFF94A3B8);
  static const Color scrim = Color(0x800B0F17);

  // Status
  static const Color success = Color(0xFF059669);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);

  // Gradients
  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFFFFF),
      Color(0xFFF2F8FE),
      Color(0xFFE8F3FC),
    ],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF0284C7),
      Color(0xFF38BDF8),
    ],
  );

  static const LinearGradient heroCardOverlay = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.transparent,
      Color(0xCC0B0F17),
    ],
  );

  static const LinearGradient glassCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xF5FFFFFF),
      Color(0xEAF0F7FE),
    ],
  );

  static const LinearGradient playerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF142238),
      Color(0xFF0D1420),
      Color(0xFF070A10),
    ],
  );

  static const LinearGradient cardImageOverlay = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.transparent,
      Color(0xD90B0F17),
    ],
  );

  static const LinearGradient scrimGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.transparent,
      Color(0xA60B0F17),
    ],
  );
}
