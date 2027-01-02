import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

enum TwilightSceneMode {
  header, // Top flowing ice-white + sky-blue silk waves fading into content
  fullBleed, // Full-screen dark player backdrop for crisp cover/lyric legibility
  subtle, // Soft ambient sky-blue header wash
}

/// Flowing white & sky-blue silk wave background matching the SWARVA reference UI.
/// Keeps the legacy class name `TwilightSceneBackground` for drop-in compatibility.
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
    final effectiveHeight = height ??
        (mode == TwilightSceneMode.header
            ? screenHeight * 0.42
            : screenHeight);

    final isFullBleed = mode == TwilightSceneMode.fullBleed;

    return Stack(
      children: [
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: isFullBleed ? const Color(0xFF0B0F17) : AppColors.bgBase,
              gradient: isFullBleed
                  ? AppColors.playerGradient
                  : AppColors.pageGradient,
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: effectiveHeight,
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: CustomPaint(
              size: Size(double.infinity, effectiveHeight),
              painter: _SwarvaSkyWavePainter(isFullBleed: isFullBleed),
            ),
          ),
        ),
        if (mode == TwilightSceneMode.header)
          Positioned(
            top: effectiveHeight * 0.55,
            left: 0,
            right: 0,
            height: effectiveHeight * 0.45 + 2,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    AppColors.bgBase.withValues(alpha: 0.72),
                    AppColors.bgBase,
                  ],
                  stops: const [0.0, 0.58, 1.0],
                ),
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
            AppColors.swarvaSky.withValues(alpha: 0.22),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset(w * 0.8, h * 0.16), radius: w * 0.7));
      canvas.drawCircle(Offset(w * 0.8, h * 0.16), w * 0.7, orbPaint);
      return;
    }

    // Crisp pure white top fading into luminous ice-blue
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFF0F7FE),
          Color(0xFFE4F1FC),
        ],
        stops: [0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // Subtle right sky-blue ambient glow orb
    final glowRight = Offset(w * 0.92, h * 0.18);
    canvas.drawCircle(
      glowRight,
      w * 0.55,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF7DD3FC).withValues(alpha: 0.30),
            const Color(0xFFBAE6FD).withValues(alpha: 0.12),
            Colors.transparent,
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(center: glowRight, radius: w * 0.55)),
    );

    // Subtle left silk wave ribbon
    final wave1 = Path()
      ..moveTo(-w * 0.05, h * 0.32)
      ..cubicTo(
        w * 0.22, h * 0.08,
        w * 0.55, h * 0.52,
        w * 1.08, h * 0.20,
      )
      ..lineTo(w * 1.08, h * 0.42)
      ..cubicTo(
        w * 0.58, h * 0.68,
        w * 0.24, h * 0.24,
        -w * 0.05, h * 0.50,
      )
      ..close();
    canvas.drawPath(
      wave1,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            const Color(0xFF38BDF8).withValues(alpha: 0.10),
            const Color(0xFF0EA5E9).withValues(alpha: 0.14),
            const Color(0xFFBAE6FD).withValues(alpha: 0.06),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Secondary soft sky ribbon
    final wave2 = Path()
      ..moveTo(-w * 0.05, h * 0.60)
      ..cubicTo(
        w * 0.30, h * 0.40,
        w * 0.70, h * 0.78,
        w * 1.08, h * 0.46,
      )
      ..lineTo(w * 1.08, h * 0.62)
      ..cubicTo(
        w * 0.70, h * 0.88,
        w * 0.30, h * 0.52,
        -w * 0.05, h * 0.74,
      )
      ..close();
    canvas.drawPath(
      wave2,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            const Color(0xFFBAE6FD).withValues(alpha: 0.22),
            const Color(0xFF7DD3FC).withValues(alpha: 0.12),
            const Color(0xFF38BDF8).withValues(alpha: 0.20),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  @override
  bool shouldRepaint(covariant _SwarvaSkyWavePainter oldDelegate) =>
      oldDelegate.isFullBleed != isFullBleed;
}
