import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

/// Crisp vector SWARVA brand mark: sleek 3.5mm audio jack morphing into a
/// smooth acoustic waveform "S" + exact spelled wordmark "SWARVA".
class SwarvaBrandLogo extends StatelessWidget {
  final double markHeight;
  final double fontSize;
  final Color inkColor;
  final Color accentColor;
  final bool showWordmark;

  const SwarvaBrandLogo({
    super.key,
    this.markHeight = 28,
    this.fontSize = 21,
    this.inkColor = AppColors.swarvaBlack,
    this.accentColor = AppColors.swarvaSky,
    this.showWordmark = true,
  });

  @override
  Widget build(BuildContext context) {
    final markWidth = markHeight * 2.05;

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
            const SizedBox(width: 4),
            Text(
              'SWARVA',
              maxLines: 1,
              softWrap: false,
              style: GoogleFonts.poppins(
                color: inkColor,
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.6,
                height: 1.0,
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
    final midY = h * 0.52;

    final fillPaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.fill;

    // 3.5mm plug tip
    final tipRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.02, midY - h * 0.06, w * 0.14, h * 0.12),
      Radius.circular(h * 0.06),
    );
    canvas.drawRRect(tipRect, fillPaint);

    // Subtle divider rings on jack tip
    final cutPaint = Paint()
      ..color = AppColors.surface1
      ..strokeWidth = (h * 0.035).clamp(0.8, 1.8);
    canvas.drawLine(
      Offset(w * 0.075, midY - h * 0.07),
      Offset(w * 0.075, midY + h * 0.07),
      cutPaint,
    );
    canvas.drawLine(
      Offset(w * 0.11, midY - h * 0.07),
      Offset(w * 0.11, midY + h * 0.07),
      cutPaint,
    );

    // Plug barrel
    final barrel = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.16, midY - h * 0.16, w * 0.15, h * 0.32),
      Radius.circular(h * 0.05),
    );
    canvas.drawRRect(barrel, fillPaint);

    // Continuous smooth acoustic waveform path
    final strokePaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (h * 0.115).clamp(2.2, 4.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final wave = Path()
      ..moveTo(w * 0.31, midY)
      ..cubicTo(
        w * 0.37, midY,
        w * 0.39, h * 0.78,
        w * 0.45, h * 0.76,
      )
      ..cubicTo(
        w * 0.51, h * 0.74,
        w * 0.51, h * 0.24,
        w * 0.58, h * 0.26,
      )
      ..cubicTo(
        w * 0.65, h * 0.28,
        w * 0.65, h * 0.84,
        w * 0.73, h * 0.82,
      )
      ..cubicTo(
        w * 0.80, h * 0.80,
        w * 0.82, h * 0.14,
        w * 0.89, h * 0.18,
      )
      ..cubicTo(
        w * 0.94, h * 0.21,
        w * 0.94, h * 0.48,
        w * 0.97, h * 0.56,
      );
    canvas.drawPath(wave, strokePaint);

    // Sky-blue acoustic dot accent
    canvas.drawCircle(
      Offset(w * 0.91, h * 0.80),
      (h * 0.095).clamp(2.0, 4.0),
      Paint()..color = accentColor,
    );
  }

  @override
  bool shouldRepaint(covariant _AudioJackWaveformPainter oldDelegate) =>
      oldDelegate.inkColor != inkColor || oldDelegate.accentColor != accentColor;
}
