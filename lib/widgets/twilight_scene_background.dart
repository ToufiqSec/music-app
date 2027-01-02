import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

enum TwilightSceneMode {
  header, // Full-viewport luminous sky-blue flowing glass backdrop
  fullBleed, // Dark atmospheric player backdrop for lyric/cover contrast
  subtle, // Lighter ambient sky-blue backdrop
}

/// Full-screen luminous sky-blue silk wave backdrop so semi-translucent
/// frosted glass panels visibly refract light, glow, and wave depth beneath them.
class TwilightSceneBackground extends StatelessWidget {
  final Widget? child;
  final TwilightSceneMode mode;
  final double? height;
  final double opacity;

  const TwilightSceneBackground({
    super.key,
    this.child,
    this.mode = TwilightSceneMode.header,
    this.height,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final effectiveHeight = height ?? screenHeight;
    final isFullBleed = mode == TwilightSceneMode.fullBleed;

    return Stack(
      children: [
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: isFullBleed ? const Color(0xFF0B0F17) : const Color(0xFFC5E3F8),
              gradient: isFullBleed
                  ? AppColors.playerGradient
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFE7F4FC),
                        Color(0xFFC4E2F7),
                        Color(0xFF9ACCF1),
                        Color(0xFF81BCEB),
                      ],
                      stops: [0.0, 0.34, 0.68, 1.0],
                    ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: effectiveHeight,
          child: Opacity(
            opacity: (mode == TwilightSceneMode.subtle ? opacity * 0.65 : opacity)
                .clamp(0.0, 1.0),
            child: CustomPaint(
              size: Size(double.infinity, effectiveHeight),
              painter: _SwarvaSkyWavePainter(isFullBleed: isFullBleed),
            ),
          ),
        ),
        if (child != null) Positioned.fill(child: child!),
      ],
    );
  }
}

class _SwarvaSkyWavePainter extends CustomPainter {
  final bool isFullBleed;

  _SwarvaSkyWavePainter({this.isFullBleed = false});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (isFullBleed) {
      final orbPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.swarvaSky.withValues(alpha: 0.28),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset(w * 0.8, h * 0.16), radius: w * 0.7));
      canvas.drawCircle(Offset(w * 0.8, h * 0.16), w * 0.7, orbPaint);
      return;
    }

    // Top-left luminous highlight glow orb
    final glowTopLeft = Offset(w * 0.14, h * 0.08);
    canvas.drawCircle(
      glowTopLeft,
      w * 0.65,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.72),
            const Color(0xFFE0F2FE).withValues(alpha: 0.35),
            Colors.transparent,
          ],
          stops: const [0.0, 0.50, 1.0],
        ).createShader(Rect.fromCircle(center: glowTopLeft, radius: w * 0.65)),
    );

    // Mid-right vibrant sky-blue ambient neon glow orb
    final glowRight = Offset(w * 0.90, h * 0.32);
    canvas.drawCircle(
      glowRight,
      w * 0.72,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF38BDF8).withValues(alpha: 0.42),
            const Color(0xFF0EA5E9).withValues(alpha: 0.18),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: glowRight, radius: w * 0.72)),
    );

    // Lower-left glowing cyan depth orb for mini-player / bottom-nav glass refraction
    final glowBottomLeft = Offset(w * 0.18, h * 0.82);
    canvas.drawCircle(
      glowBottomLeft,
      w * 0.68,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF0284C7).withValues(alpha: 0.28),
            const Color(0xFF38BDF8).withValues(alpha: 0.16),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: glowBottomLeft, radius: w * 0.68)),
    );

    // Sweeping upper silk ribbon
    final wave1 = Path()
      ..moveTo(-w * 0.08, h * 0.16)
      ..cubicTo(
        w * 0.26, h * 0.02,
        w * 0.58, h * 0.26,
        w * 1.10, h * 0.10,
      )
      ..lineTo(w * 1.10, h * 0.26)
      ..cubicTo(
        w * 0.58, h * 0.38,
        w * 0.26, h * 0.14,
        -w * 0.08, h * 0.28,
      )
      ..close();
    canvas.drawPath(
      wave1,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.white.withValues(alpha: 0.24),
            const Color(0xFF7DD3FC).withValues(alpha: 0.28),
            const Color(0xFF0EA5E9).withValues(alpha: 0.18),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Sweeping mid-screen luminous ribbon
    final wave2 = Path()
      ..moveTo(-w * 0.08, h * 0.44)
      ..cubicTo(
        w * 0.32, h * 0.32,
        w * 0.68, h * 0.58,
        w * 1.10, h * 0.40,
      )
      ..lineTo(w * 1.10, h * 0.58)
      ..cubicTo(
        w * 0.68, h * 0.72,
        w * 0.32, h * 0.46,
        -w * 0.08, h * 0.58,
      )
      ..close();
    canvas.drawPath(
      wave2,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            const Color(0xFF38BDF8).withValues(alpha: 0.24),
            Colors.white.withValues(alpha: 0.30),
            const Color(0xFF0284C7).withValues(alpha: 0.22),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Deep lower silk wave behind frosted mini-player & bottom bar
    final wave3 = Path()
      ..moveTo(-w * 0.08, h * 0.78)
      ..cubicTo(
        w * 0.28, h * 0.68,
        w * 0.72, h * 0.88,
        w * 1.10, h * 0.74,
      )
      ..lineTo(w * 1.10, h * 1.05)
      ..lineTo(-w * 0.08, h * 1.05)
      ..close();
    canvas.drawPath(
      wave3,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF0EA5E9).withValues(alpha: 0.22),
            const Color(0xFF0284C7).withValues(alpha: 0.30),
            const Color(0xFF38BDF8).withValues(alpha: 0.22),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  @override
  bool shouldRepaint(covariant _SwarvaSkyWavePainter oldDelegate) =>
      oldDelegate.isFullBleed != isFullBleed;
}
