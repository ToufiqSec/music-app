import 'dart:ui';
import 'package:flutter/material.dart';

/// Reusable semi-translucent frosted glass panel matching SWARVA's sky-blue
/// liquid glass UI: backdrop blur, translucent tint, crisp white specular rim,
/// delicate top shine edge, and deep ambient shadow depth.
class FrostedGlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final double blurSigma;
  final double topOpacity;
  final double bottomOpacity;
  final Color borderColor;
  final double borderWidth;
  final List<BoxShadow> boxShadow;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final bool showTopSpecular;

  const FrostedGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.blurSigma = 20.0,
    this.topOpacity = 0.42,
    this.bottomOpacity = 0.24,
    this.borderColor = const Color(0xCCFFFFFF),
    this.borderWidth = 1.15,
    this.boxShadow = const [
      BoxShadow(
        color: Color(0x260A3660),
        blurRadius: 22,
        offset: Offset(0, 8),
      ),
      BoxShadow(
        color: Color(0x1A0EA5E9),
        blurRadius: 14,
        offset: Offset(0, 2),
      ),
    ],
    this.padding,
    this.width,
    this.height,
    this.showTopSpecular = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: boxShadow,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: topOpacity),
                  Colors.white.withValues(alpha: bottomOpacity),
                ],
              ),
              border: Border.all(
                color: borderColor,
                width: borderWidth,
              ),
            ),
            child: showTopSpecular
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        top: 0,
                        left: 16,
                        right: 16,
                        height: 1.1,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0.0),
                                  Colors.white.withValues(alpha: 0.72),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      child,
                    ],
                  )
                : child,
          ),
        ),
      ),
    );
  }
}
