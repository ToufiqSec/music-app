import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

/// SWARVA brand logo matching the user's exact reference mark:
/// chunky black 3.5mm audio jack flowing into a bold two-peak acoustic waveform
/// with round baseline dot, followed flush by rounded tubular "warva" typography.
///
/// Exposed semantically as "SWARVA" for accessibility.
class SwarvaBrandLogo extends StatelessWidget {
  final double markHeight;
  final double fontSize;
  final Color inkColor;
  final Color accentColor;
  final bool showWordmark;

  const SwarvaBrandLogo({
    super.key,
    this.markHeight = 36,
    this.fontSize = 26,
    this.inkColor = AppColors.swarvaBlack,
    this.accentColor = AppColors.swarvaBlack,
    this.showWordmark = true,
  });

  @override
  Widget build(BuildContext context) {
    final markWidth = markHeight * 2.18;

    return Semantics(
      label: 'SWARVA',
      excludeSemantics: true,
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
                dotColor: accentColor,
              ),
            ),
          ),
          if (showWordmark) ...[
            SizedBox(width: (markHeight * 0.08).clamp(2.0, 4.0)),
            Transform.translate(
              offset: Offset(0, markHeight * 0.06),
              child: Text(
                'warva',
                maxLines: 1,
                softWrap: false,
                style: GoogleFonts.comfortaa(
                  color: inkColor,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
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
  final Color dotColor;

  const _AudioJackWaveformPainter({
    required this.inkColor,
    required this.dotColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final midY = h * 0.48;

    final fillPaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 3.5mm TRS audio jack tip, ring, and sleeve (truly transparent divider gaps)
    final tipPath = Path()
      ..moveTo(w * 0.012, midY)
      ..quadraticBezierTo(w * 0.016, midY - h * 0.056, w * 0.045, midY - h * 0.056)
      ..lineTo(w * 0.072, midY - h * 0.046)
      ..lineTo(w * 0.072, midY + h * 0.046)
      ..lineTo(w * 0.045, midY + h * 0.056)
      ..quadraticBezierTo(w * 0.016, midY + h * 0.056, w * 0.012, midY)
      ..close();
    canvas.drawPath(tipPath, fillPaint);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.088, midY - h * 0.050, w * 0.028, h * 0.100),
        Radius.circular(h * 0.012),
      ),
      fillPaint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.132, midY - h * 0.050, w * 0.032, h * 0.100),
        Radius.circular(h * 0.012),
      ),
      fillPaint,
    );

    // Solid chunky plug barrel housing
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.172, midY - h * 0.125, w * 0.145, h * 0.250),
        Radius.circular(h * 0.032),
      ),
      fillPaint,
    );

    // Fluid two-peak monochrome acoustic wave matching the reference screenshot:
    // smaller first crest, tall sweeping second crest dropping to a bold round dot
    final strokePaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (h * 0.118).clamp(2.8, 5.2)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final wave = Path()
      ..moveTo(w * 0.312, midY)
      ..cubicTo(
        w * 0.358, midY,
        w * 0.376, h * 0.72,
        w * 0.422, h * 0.72,
      )
      ..cubicTo(
        w * 0.470, h * 0.72,
        w * 0.478, h * 0.28,
        w * 0.532, h * 0.28,
      )
      ..cubicTo(
        w * 0.586, h * 0.28,
        w * 0.602, h * 0.88,
        w * 0.668, h * 0.88,
      )
      ..cubicTo(
        w * 0.734, h * 0.88,
        w * 0.752, h * 0.10,
        w * 0.830, h * 0.10,
      )
      ..cubicTo(
        w * 0.896, h * 0.10,
        w * 0.922, h * 0.36,
        w * 0.952, h * 0.55,
      );
    canvas.drawPath(wave, strokePaint);

    // Bold solid black dot tucked at the bottom-right valley (matches reference)
    canvas.drawCircle(
      Offset(w * 0.938, h * 0.80),
      (h * 0.105).clamp(2.8, 4.8),
      Paint()
        ..color = dotColor
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _AudioJackWaveformPainter oldDelegate) =>
      oldDelegate.inkColor != inkColor || oldDelegate.dotColor != dotColor;
}
