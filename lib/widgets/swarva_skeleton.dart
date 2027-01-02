import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Shared Skeletonizer wrapper tuned to SWARVA's frosted light-glass palette.
/// Pass [dark] = true when rendering inside dark modal sheets.
class SwarvaSkeletonizer extends StatelessWidget {
  final bool enabled;
  final bool dark;
  final Widget child;

  const SwarvaSkeletonizer({
    super.key,
    required this.enabled,
    required this.child,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final effect = dark
        ? const ShimmerEffect(
            baseColor: Color(0xFF28263A),
            highlightColor: Color(0xFF3E3B56),
            duration: Duration(milliseconds: 1200),
          )
        : const ShimmerEffect(
            baseColor: Color(0xFFDCEBF6),
            highlightColor: Color(0xFFF5FAFE),
            duration: Duration(milliseconds: 1200),
          );

    return Skeletonizer(
      enabled: enabled,
      effect: effect,
      child: child,
    );
  }
}
