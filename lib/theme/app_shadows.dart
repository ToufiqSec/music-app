import 'package:flutter/material.dart';

/// Soft sky-blue-tinted elevation, shadow, and frosted-white glass tokens for SWARVA.
class AppShadows {
  static const BoxShadow shadowSoft = BoxShadow(
    color: Color(0x1F0B3B66),
    blurRadius: 22.0,
    offset: Offset(0, 8),
    spreadRadius: 0.0,
  );

  static const BoxShadow shadowFloat = BoxShadow(
    color: Color(0x2B0284C7),
    blurRadius: 28.0,
    offset: Offset(0, 10),
    spreadRadius: -2.0,
  );

  // Frosted white glass specifications
  static const double glassBlurSigma = 20.0;
  static const Color glassFill = Color(0xE8FFFFFF);
  static const Color glassBorderColor = Color(0xFFD6E6F5);
  static const double glassBorderWidth = 1.1;

  static List<BoxShadow> get card => const [shadowSoft];
  static const BoxShadow cardShadow = shadowSoft;
}
