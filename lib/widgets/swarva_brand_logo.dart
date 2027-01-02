import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

/// Refined vector SWARVA brand mark: balanced 3.5mm audio jack plug flowing
/// seamlessly into a smooth harmonic acoustic waveform + crisp "SWARVA" wordmark.
///
/// Uses discrete plug segments so divider rings stay truly transparent on any
/// surface color without hardcoded cutout fills.
class SwarvaBrandLogo extends StatelessWidget {
  final double markHeight;
  final double fontSize;
  final Color inkColor;
  final Color accentColor;
  final bool showWordmark;

  const SwarvaBrandLogo({
    super.key,
    this.markHeight = 30,
    this.fontSize = 21,
    this.inkColor = AppColors.swarvaBlack,
    this.accentColor = AppColors.swarvaSky,
    this.showWordmark = true,
  });

  @override
  Widget build(BuildContext context) {
    final markWidth = markHeight * 2.15;

    return Semantics(
      label: 'SWARVA',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: markWidth,
            height: markHeight,
            child: CustomPaint(
              painter: _AudioJackWaveformPainter(
                inkColor: inkColor,
                accentColor: accentColor,
              ),
            ),
          ),
          if (showWordmark) ...[
            SizedBox(width: (markHeight * 0.24).clamp(6.0, 10.0)),
            Padding(
              padding: const EdgeInsets.only(top: 1.0),
              child: Text(
                'SWARVA',
                maxLines: 1,
                softWrap: false,
                style: GoogleFonts.poppins(
                  color: inkColor,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  height: 1.0,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AudioJackWaveformPainter extends CustomPainter {
  final Color inkColor;
  final Color accentColor;

  const _AudioJackWaveformPainter({
    required this.inkColor,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final midY = h * 0.50;

    final fillPaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 3.5mm TRS jack tip, middle ring, and contact sleeve (truly transparent gaps)
    final tipPath = Path()
      ..moveTo(w * 0.015, midY)
      ..quadraticBezierTo(w * 0.018, midY - h * 0.068, w * 0.048, midY - h * 0.068)
      ..lineTo(w * 0.072, midY - h * 0.056)
      ..lineTo(w * 0.072, midY + h * 0.056)
      ..lineTo(w * 0.048, midY + h * 0.068)
      ..quadraticBezierTo(w * 0.018, midY + h * 0.068, w * 0.015, midY)
      ..close();
    canvas.drawPath(tipPath, fillPaint);

    // Ring segment
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.088, midY - h * 0.060, w * 0.028, h * 0.120),
        Radius.circular(h * 0.018),
      ),
      fillPaint,
    );

    // Sleeve segment
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.130, midY - h * 0.060, w * 0.032, h * 0.120),
        Radius.circular(h * 0.018),
      ),
      fillPaint,
    );

    // Jack barrel housing
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.168, midY - h * 0.155, w * 0.145, h * 0.310),
        Radius.circular(h * 0.055),
      ),
      fillPaint,
    );

    // Smooth, balanced harmonic acoustic waveform morphing out of the plug barrel
    final strokePaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (h * 0.105).clamp(2.2, 4.2)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final wave = Path()
      ..moveTo(w * 0.310, midY)
      ..cubicTo(
        w * 0.365, midY,
        w * 0.375, h * 0.74,
        w * 0.435, h * 0.74,
      )
      ..cubicTo(
        w * 0.495, h * 0.74,
        w * 0.505, h * 0.28,
        w * 0.570, h * 0.28,
      )
      ..cubicTo(
        w * 0.635, h * 0.28,
        w * 0.648, h * 0.85,
        w * 0.720, h * 0.85,
      )
      ..cubicTo(
        w * 0.792, h * 0.85,
        w * 0.808, h * 0.13,
        w * 0.878, h * 0.13,
      )
      ..cubicTo(
        w * 0.935, h * 0.13,
        w * 0.945, h * 0.42,
        w * 0.968, h * 0.52,
      );
    canvas.drawPath(wave, strokePaint);

    // Refined sky-blue acoustic dot tucked neatly at the wave's right valley
    canvas.drawCircle(
      Offset(w * 0.935, h * 0.80),
      (h * 0.085).clamp(2.2, 4.0),
      Paint()
        ..color = accentColor
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _AudioJackWaveformPainter oldDelegate) =>
      oldDelegate.inkColor != inkColor || oldDelegate.accentColor != accentColor;
}
