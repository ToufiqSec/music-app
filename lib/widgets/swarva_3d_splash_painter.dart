import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Pure vector 3D-projected CustomPainter that morphs the SWARVA S-cable audio
/// jack app icon into the two-peak acoustic waveform and rounded "warva"
/// wordmark inside an extruded glass squircle card.
///
/// Zero external assets or video decoding required; runs smoothly at 60 FPS
/// on all screen sizes using pure perspective projection math.
class Swarva3DSplashPainter extends CustomPainter {
  /// Normalized intro choreography progress in `[0.0, 1.0]`.
  final double progress;

  /// Continuous ambient clock in seconds (breathing float, dot pulse, orbs).
  final double idleClock;

  /// Optional interactive user drag tilt in radians (yaw around Y axis).
  final double dragYaw;

  /// Optional interactive user drag tilt in radians (pitch around X axis).
  final double dragPitch;

  /// Uses Swarva's official Ice-White & Sky-Blue backdrop by default.
  /// When `true`, renders the dark violet-sky radial studio glow backdrop.
  final bool useDarkGlow;

  const Swarva3DSplashPainter({
    required this.progress,
    this.idleClock = 0.0,
    this.dragYaw = 0.0,
    this.dragPitch = 0.0,
    this.useDarkGlow = false,
  });

  static const int _sampleCount = 72;
  static const double _iconShiftX = -0.15;
  static const double _logoCenterRaw = 0.78;
  static const double _logoScale = 0.86;

  static double _toLogoX(double x) => (x - _logoCenterRaw) * _logoScale;
  static double _toLogoY(double y) => y * _logoScale;

  // --- Precomputed arc-length resampled geometry (zero per-frame alloc) ---

  static final List<Offset> _iconPts = _samplePathSegments(
    const [
      [Offset(0.44, -0.52), Offset(0.30, -0.52), Offset(0.20, -0.54), Offset(0.06, -0.56)],
      [Offset(0.06, -0.56), Offset(-0.28, -0.60), Offset(-0.42, -0.39), Offset(-0.38, -0.19)],
      [Offset(-0.38, -0.19), Offset(-0.34, 0.01), Offset(-0.04, 0.03), Offset(0.20, 0.08)],
      [Offset(0.20, 0.08), Offset(0.46, 0.14), Offset(0.48, 0.41), Offset(0.24, 0.52)],
      [Offset(0.24, 0.52), Offset(0.04, 0.61), Offset(-0.26, 0.56), Offset(-0.36, 0.40)],
    ]
        .map((seg) => seg.map((p) => Offset(p.dx + _iconShiftX, p.dy)).toList())
        .toList(),
    _sampleCount,
  );

  static final List<Offset> _wavePts = _samplePathSegments(
    const [
      [Offset(-1.12, -0.02), Offset(-1.00, -0.02), Offset(-0.96, 0.34), Offset(-0.84, 0.34)],
      [Offset(-0.84, 0.34), Offset(-0.72, 0.34), Offset(-0.69, -0.28), Offset(-0.55, -0.28)],
      [Offset(-0.55, -0.28), Offset(-0.41, -0.28), Offset(-0.38, 0.50), Offset(-0.20, 0.50)],
      [Offset(-0.20, 0.50), Offset(-0.02, 0.50), Offset(0.03, -0.50), Offset(0.23, -0.50)],
      [Offset(0.23, -0.50), Offset(0.40, -0.50), Offset(0.46, -0.14), Offset(0.51, 0.12)],
    ]
        .map((seg) => seg.map((p) => Offset(_toLogoX(p.dx), _toLogoY(p.dy))).toList())
        .toList(),
    _sampleCount,
  );

  static final List<_SwarvaLetter> _letters = _buildLetters();

  static final List<_AmbientParticle> _particles = List.generate(34, (i) {
    final ang = (i / 34.0) * math.pi * 2.0 + math.sin(i * 1.7) * 0.4;
    final rad = 1.65 + (i % 7) * 0.32;
    return _AmbientParticle(
      baseX: math.cos(ang) * rad * 1.45,
      baseY: math.sin(ang) * rad * 0.72,
      baseZ: -0.9 + ((i * 37) % 100) / 100.0 * 1.8,
      radius: 0.018 + (i % 4) * 0.0085,
      speed: 0.55 + (i % 5) * 0.18,
      phase: i * 0.73,
      variant: i % 3,
    );
  });

  static List<_SwarvaLetter> _buildLetters() {
    const double yTop = -0.115;
    const double yMid = 0.090;
    const double yBot = 0.295;
    const double aR = 0.205;
    const double baseX = 0.76;

    List<Offset> arcPts(
      double cx,
      double cy,
      double rx,
      double ry,
      double a0,
      double a1, [
      int steps = 22,
    ]) {
      return List.generate(steps + 1, (i) {
        final a = _lerp(a0, a1, i / steps);
        return Offset(cx + math.cos(a) * rx, cy + math.sin(a) * ry);
      });
    }

    final wStrokes = [
      <Offset>[
        const Offset(baseX, yTop),
        const Offset(baseX, yBot - 0.12),
        ...arcPts(baseX + 0.12, yBot - 0.12, 0.12, 0.12, math.pi, 0.0, 14),
        const Offset(baseX + 0.24, yMid - 0.04),
        const Offset(baseX + 0.24, yBot - 0.12),
        ...arcPts(baseX + 0.36, yBot - 0.12, 0.12, 0.12, math.pi, 0.0, 14),
        const Offset(baseX + 0.48, yTop),
      ],
    ];

    const double a1x = baseX + 0.88;
    final a1Strokes = [
      arcPts(a1x, yMid, aR, aR, 0.0, math.pi * 2.0, 32),
      const [Offset(a1x + aR, yTop + 0.01), Offset(a1x + aR, yBot)],
    ];

    const double rx = baseX + 1.29;
    final rStrokes = [
      const [Offset(rx, yTop + 0.01), Offset(rx, yBot)],
      arcPts(rx + 0.17, yTop + 0.17, 0.17, 0.17, math.pi, math.pi * 1.58, 16),
    ];

    const double vx = baseX + 1.58;
    const vStrokes = [
      [Offset(vx, yTop), Offset(vx + 0.18, yBot - 0.01), Offset(vx + 0.36, yTop)],
    ];

    const double a2x = baseX + 2.29;
    final a2Strokes = [
      arcPts(a2x, yMid, aR, aR, 0.0, math.pi * 2.0, 32),
      const [Offset(a2x + aR, yTop + 0.01), Offset(a2x + aR, yBot)],
    ];

    _SwarvaLetter mapLetter(double cx, List<List<Offset>> strokes) {
      return _SwarvaLetter(
        cx: _toLogoX(cx),
        strokes: strokes
            .map((st) => st.map((p) => Offset(_toLogoX(p.dx), _toLogoY(p.dy))).toList())
            .toList(),
      );
    }

    return [
      mapLetter(baseX + 0.24, wStrokes),
      mapLetter(a1x, a1Strokes),
      mapLetter(rx + 0.09, rStrokes),
      mapLetter(vx + 0.18, vStrokes),
      mapLetter(a2x, a2Strokes),
    ];
  }

  static Offset _cubicPoint(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final u = 1.0 - t;
    final u2 = u * u;
    final t2 = t * t;
    return Offset(
      u2 * u * p0.dx + 3 * u2 * t * p1.dx + 3 * u * t2 * p2.dx + t2 * t * p3.dx,
      u2 * u * p0.dy + 3 * u2 * t * p1.dy + 3 * u * t2 * p2.dy + t2 * t * p3.dy,
    );
  }

  static List<Offset> _samplePathSegments(List<List<Offset>> segments, int count) {
    final raw = <Offset>[];
    const perSeg = 40;
    for (final s in segments) {
      for (int i = 0; i < perSeg; i++) {
        raw.add(_cubicPoint(s[0], s[1], s[2], s[3], i / perSeg));
      }
    }
    raw.add(segments.last[3]);

    final dists = <double>[0.0];
    double total = 0.0;
    for (int i = 1; i < raw.length; i++) {
      total += (raw[i] - raw[i - 1]).distance;
      dists.add(total);
    }

    final out = <Offset>[];
    for (int i = 0; i < count; i++) {
      final target = (i / (count - 1)) * total;
      int lo = 0;
      int hi = dists.length - 1;
      while (lo + 1 < hi) {
        final mid = (lo + hi) >> 1;
        if (dists[mid] <= target) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      final span = (dists[hi] - dists[lo]) == 0.0 ? 1.0 : (dists[hi] - dists[lo]);
      final f = (target - dists[lo]) / span;
      out.add(Offset(
        _lerp(raw[lo].dx, raw[hi].dx, f),
        _lerp(raw[lo].dy, raw[hi].dy, f),
      ));
    }
    return out;
  }

  // --- Easing math ---
  static double _clamp(double v, double a, double b) => v < a ? a : (v > b ? b : v);
  static double _lerp(double a, double b, double t) => a + (b - a) * t;
  static double _seg(double t, double a, double b) => _clamp((t - a) / (b - a), 0.0, 1.0);
  static double _easeOutCubic(double x) => 1.0 - math.pow(1.0 - x, 3).toDouble();
  static double _easeInOutCubic(double x) =>
      x < 0.5 ? 4.0 * x * x * x : 1.0 - math.pow(-2.0 * x + 2.0, 3).toDouble() / 2.0;
  static double _easeInOutQuart(double x) =>
      x < 0.5 ? 8.0 * x * x * x * x : 1.0 - math.pow(-2.0 * x + 2.0, 4).toDouble() / 2.0;
  static double _easeOutBack(double x) {
    const double c1 = 1.70158;
    const double c3 = c1 + 1.0;
    return 1.0 + c3 * math.pow(x - 1.0, 3).toDouble() + c1 * math.pow(x - 1.0, 2).toDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final tNorm = _clamp(progress, 0.0, 1.0);

    // Choreography intervals
    final arriveT = _easeOutBack(_seg(tNorm, 0.0, 0.25));
    final arriveFade = _easeOutCubic(_seg(tNorm, 0.0, 0.14));
    final morphT = _easeInOutQuart(_seg(tNorm, 0.30, 0.64));
    final dockSnap = _seg(tNorm, 0.60, 0.78);
    final wordT = _seg(tNorm, 0.62, 0.86);
    final settleT = _easeOutCubic(_seg(tNorm, 0.78, 1.0));

    // Responsive scale fitting both compact phones and tablets cleanly
    final baseScale = math.min(w / 5.95, h / 3.4);
    final scalePx = baseScale * _lerp(0.80, 1.0, _clamp(arriveT, 0.0, 1.15));

    // Choreographed 3D camera rotation + gentle idle living motion + touch drag
    final introYaw = _lerp(-0.55, 0.0, _easeOutCubic(_seg(tNorm, 0.0, 0.28)));
    final morphSpin = math.sin(morphT * math.pi) * 0.42;
    final idleYaw = math.sin(idleClock * 1.1) * 0.065 * settleT;
    final idlePitch = math.cos(idleClock * 0.85) * 0.045 * settleT;

    final yaw = introYaw + morphSpin + idleYaw + dragYaw;
    final pitch = _lerp(0.24, 0.0, _easeOutCubic(_seg(tNorm, 0.0, 0.30))) +
        math.sin(morphT * math.pi) * -0.14 +
        idlePitch +
        dragPitch;

    final cam = _CameraProjector(
      yaw: yaw,
      pitch: pitch,
      dist: 6.2,
      scalePx: scalePx,
      center: Offset(w * 0.5, h * 0.50),
    );

    // 1. Backdrop
    _drawBackdrop(canvas, size, tNorm);

    // 2. Background 3D floating particles
    _drawParticles(canvas, cam, scalePx, foreground: false);

    // 3. Expanding sonic pulse ring when icon arrives
    final iconPulse = _seg(tNorm, 0.10, 0.42);
    if (iconPulse > 0.0 && iconPulse < 1.0) {
      _drawPulseRing(
        canvas: canvas,
        cam: cam,
        center: const _Vec3(0.0, 0.0, -0.05),
        radius: _lerp(0.85, 2.35, _easeOutCubic(iconPulse)),
        zTilt: 0.30,
        color: useDarkGlow ? const Color(0xFFC084FC) : AppColors.swarvaSky,
        alpha: (1.0 - iconPulse) * 0.42,
        strokeWidth: 2.2,
      );
    }

    // 4. Extruded 3D glass badge (circle icon -> rounded squircle wordmark card)
    final cardHalfW = _lerp(1.02, 2.55, morphT);
    final cardHalfH = _lerp(1.02, 0.96, morphT);
    final cardCornerR = _lerp(1.02, 0.42, morphT);
    final cardDepth = _lerp(0.20, 0.15, morphT);
    _draw3DBadge(
      canvas: canvas,
      size: size,
      cam: cam,
      halfW: cardHalfW,
      halfH: cardHalfH,
      cornerR: cardCornerR,
      depth: cardDepth,
      scalePx: scalePx,
      alpha: arriveFade,
      morphT: morphT,
    );

    // 5. Morphing 3D S-cable icon -> acoustic waveform with plucked harmonic ripple
    final vibrateAmp = dockSnap > 0.0
        ? math.sin(dockSnap * math.pi * 5.0) * (1.0 - dockSnap) * 0.085
        : 0.0;
    final cable3D = List<_Vec3>.generate(_sampleCount, (i) {
      final u = i / (_sampleCount - 1);
      final a = _iconPts[i];
      final b = _wavePts[i];
      final arcLift = math.sin(morphT * math.pi) * math.sin(u * math.pi * 2.0) * 0.34;
      final vibY = vibrateAmp * math.sin(u * math.pi * 3.0);
      return _Vec3(
        _lerp(a.dx, b.dx, morphT),
        _lerp(a.dy, b.dy, morphT) + vibY,
        -0.14 + arcLift - math.sin(morphT * math.pi) * 0.16,
      );
    });

    // Luminous sky-blue energy trail traveling along the cable during morph
    if (morphT > 0.04 && morphT < 0.96) {
      final headIdx = (morphT * (_sampleCount - 1)).floor();
      final start = math.max(0, headIdx - 12);
      final end = math.min(_sampleCount, headIdx + 2);
      if (end - start >= 2) {
        _draw3DTube(
          canvas: canvas,
          cam: cam,
          pts: cable3D.sublist(start, end),
          baseRadiusPx: scalePx * 0.078,
          colorMain: AppColors.swarvaSky,
          colorEdge: AppColors.swarvaSkyDeep,
          shadowAlpha: 0.0,
          specAlpha: 0.85,
          alpha: math.sin(morphT * math.pi) * 0.65,
        );
      }
    }

    final tubeRadius = _lerp(scalePx * 0.078, scalePx * 0.060, morphT);
    _draw3DTube(
      canvas: canvas,
      cam: cam,
      pts: cable3D,
      baseRadiusPx: tubeRadius,
      colorMain: AppColors.swarvaBlack,
      colorEdge: const Color(0xFF334155),
      shadowAlpha: 0.14,
      specAlpha: 0.46,
      alpha: arriveFade,
    );

    // 6. 3D metallic 3.5mm TRS audio jack tracking cable[0]
    final jackAnchor = cable3D.first;
    final jackAngle = _lerp(0.0, math.pi, _easeInOutCubic(morphT)) -
        math.sin(morphT * math.pi) * 0.45;
    final jackScale = _lerp(0.82, 1.02 * _logoScale, morphT);
    _draw3DJack(
      canvas: canvas,
      cam: cam,
      anchor: jackAnchor,
      angleRad: jackAngle,
      scale: jackScale,
      alpha: arriveFade,
    );

    // Docking shockwave ring as jack locks onto the waveform
    if (dockSnap > 0.0 && dockSnap < 0.85) {
      final ds = dockSnap / 0.85;
      _drawPulseRing(
        canvas: canvas,
        cam: cam,
        center: _Vec3(jackAnchor.x - 0.12, jackAnchor.y, jackAnchor.z - 0.04),
        radius: _lerp(0.08, 0.82, _easeOutCubic(ds)),
        zTilt: 0.25,
        color: AppColors.swarvaSky,
        alpha: (1.0 - ds) * 0.72,
        strokeWidth: 2.4,
      );
    }

    // 7. 3D glowing energy dot arcing from S-cable bottom-left to waveform valley
    const dotStart = _Vec3(-0.45 + _iconShiftX, 0.28, -0.18);
    final dotEnd = _Vec3(_toLogoX(0.49), _toLogoY(0.39), -0.14);
    final dotPos = _Vec3(
      _lerp(dotStart.x, dotEnd.x, morphT),
      _lerp(dotStart.y, dotEnd.y, morphT) - math.sin(morphT * math.pi) * 0.62,
      _lerp(dotStart.z, dotEnd.z, morphT) - math.sin(morphT * math.pi) * 0.38,
    );
    final dotRadius = _lerp(0.095, 0.082, morphT) *
        (1.0 + math.sin(idleClock * 4.2) * 0.04 * settleT);
    final dotBlueMix = _lerp(1.0, 0.06, _easeInOutCubic(_seg(tNorm, 0.45, 0.72)));
    final dotGlow = _lerp(0.95, 0.30, _easeInOutCubic(_seg(tNorm, 0.45, 0.78))) +
        math.sin(idleClock * 4.2) * 0.14 * settleT;
    _draw3DDot(
      canvas: canvas,
      cam: cam,
      pos: dotPos,
      radiusWorld: dotRadius,
      scalePx: scalePx,
      blueMix: dotBlueMix,
      glowStrength: dotGlow,
      alpha: arriveFade,
    );

    // 8. Staggered 3D-flipping tubular "warva" wordmark letters
    for (int idx = 0; idx < _letters.length; idx++) {
      final letter = _letters[idx];
      final lt = _seg(wordT, idx * 0.11, idx * 0.11 + 0.56);
      if (lt <= 0.001) continue;
      final ease = _easeOutBack(lt);
      final alpha = _easeOutCubic(_clamp(lt * 1.4, 0.0, 1.0));
      final popZ = _lerp(0.45, -0.13, _clamp(ease, 0.0, 1.15));
      final popY = _lerp(0.24, 0.0, _clamp(ease, 0.0, 1.12));
      final rotLocalY = _lerp(1.15, 0.0, _easeOutCubic(lt));
      final cL = math.cos(rotLocalY);
      final sL = math.sin(rotLocalY);

      for (final st in letter.strokes) {
        final transformed = st.map((p) {
          final dx = p.dx - letter.cx;
          return _Vec3(
            letter.cx + dx * cL,
            p.dy + popY,
            popZ - dx * sL * 0.4,
          );
        }).toList();
        _draw3DTube(
          canvas: canvas,
          cam: cam,
          pts: transformed,
          baseRadiusPx: scalePx * 0.049,
          colorMain: AppColors.swarvaBlack,
          colorEdge: const Color(0xFF334155),
          shadowAlpha: 0.11 * alpha,
          specAlpha: 0.40,
          alpha: alpha,
        );
      }
    }

    // 9. Foreground 3D floating particles for parallax depth
    _drawParticles(canvas, cam, scalePx, foreground: true);
  }

  void _drawBackdrop(Canvas canvas, Size size, double tNorm) {
    final w = size.width;
    final h = size.height;
    final fullRect = Offset.zero & size;
    final maxDim = math.max(w, h);

    if (!useDarkGlow) {
      final bgPaint = Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.0, -0.04),
          radius: 0.95,
          colors: [
            Color(0xFFE0F2FE),
            Color(0xFFF2F9FF),
            Color(0xFFFFFFFF),
          ],
          stops: [0.0, 0.45, 1.0],
        ).createShader(fullRect);
      canvas.drawRect(fullRect, bgPaint);

      final ox1 = w * (0.28 + math.sin(idleClock * 0.6) * 0.05);
      final oy1 = h * (0.35 + math.cos(idleClock * 0.5) * 0.04);
      final orb1Rect = Rect.fromCircle(center: Offset(ox1, oy1), radius: w * 0.36);
      canvas.drawCircle(
        Offset(ox1, oy1),
        w * 0.36,
        Paint()
          ..shader = RadialGradient(
            colors: [
              AppColors.swarvaSkyLight.withValues(alpha: 0.18),
              AppColors.swarvaSkyLight.withValues(alpha: 0.0),
            ],
          ).createShader(orb1Rect),
      );

      final ox2 = w * (0.72 + math.cos(idleClock * 0.55) * 0.04);
      final oy2 = h * (0.66 + math.sin(idleClock * 0.45) * 0.05);
      final orb2Rect = Rect.fromCircle(center: Offset(ox2, oy2), radius: w * 0.34);
      canvas.drawCircle(
        Offset(ox2, oy2),
        w * 0.34,
        Paint()
          ..shader = RadialGradient(
            colors: [
              AppColors.swarvaSky.withValues(alpha: 0.12),
              AppColors.swarvaSky.withValues(alpha: 0.0),
            ],
          ).createShader(orb2Rect),
      );
      return;
    }

    // Optional dark violet-magenta radial light streaks backdrop
    canvas.drawRect(
      fullRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment.center,
          radius: 0.9,
          colors: [
            Color(0xFF1B1033),
            Color(0xFF0B0714),
            Color(0xFF040208),
          ],
          stops: [0.0, 0.55, 1.0],
        ).createShader(fullRect),
    );

    canvas.save();
    canvas.translate(w * 0.5, h * 0.5);
    const rayCount = 8;
    for (int i = 0; i < rayCount; i++) {
      final ang = (i / rayCount) * math.pi * 2.0 + idleClock * 0.14 + tNorm * 0.7;
      canvas.save();
      canvas.rotate(ang);
      final rayColor = i.isEven ? const Color(0xFFC044FF) : AppColors.swarvaSkyLight;
      final rayRect = Rect.fromLTWH(0, -28, maxDim * 0.65, 56);
      final rayPath = Path()
        ..moveTo(0, -4)
        ..lineTo(maxDim * 0.65, -28)
        ..lineTo(maxDim * 0.65, 28)
        ..lineTo(0, 4)
        ..close();
      canvas.drawPath(
        rayPath,
        Paint()
          ..shader = LinearGradient(
            colors: [
              rayColor.withValues(alpha: 0.22),
              rayColor.withValues(alpha: 0.08),
              rayColor.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(rayRect),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  void _drawParticles(
    Canvas canvas,
    _CameraProjector cam,
    double scalePx, {
    required bool foreground,
  }) {
    final paint = Paint()..isAntiAlias = true;
    for (final pt in _particles) {
      if (foreground ? pt.baseZ >= 0 : pt.baseZ < 0) continue;
      final pz = pt.baseZ + math.sin(idleClock * pt.speed + pt.phase) * (foreground ? 0.12 : 0.14);
      final px = pt.baseX + math.cos(idleClock * pt.speed * 0.7 + pt.phase) * (foreground ? 0.10 : 0.12);
      final py = pt.baseY + math.sin(idleClock * pt.speed * 0.8 + pt.phase) * (foreground ? 0.08 : 0.10);
      final p = cam.project(px, py, pz);

      if (!useDarkGlow) {
        paint.color = pt.variant == 0
            ? AppColors.swarvaSky.withValues(alpha: foreground ? 0.28 : 0.22)
            : (foreground
                ? const Color(0xFF7DD3FC).withValues(alpha: 0.26)
                : AppColors.swarvaSkyLight.withValues(alpha: 0.16));
      } else {
        paint.color = pt.variant == 0
            ? (foreground
                ? AppColors.swarvaSkyLight.withValues(alpha: 0.40)
                : const Color(0xFFC084FC).withValues(alpha: 0.32))
            : (foreground
                ? const Color(0xFFD8B4FE).withValues(alpha: 0.34)
                : AppColors.swarvaSkyLight.withValues(alpha: 0.28));
      }
      final r = math.max(1.0, pt.radius * (foreground ? 0.85 : 1.0) * scalePx * p.s);
      canvas.drawCircle(p.offset, r, paint);
    }
  }

  void _draw3DBadge({
    required Canvas canvas,
    required Size size,
    required _CameraProjector cam,
    required double halfW,
    required double halfH,
    required double cornerR,
    required double depth,
    required double scalePx,
    required double alpha,
    required double morphT,
  }) {
    if (alpha <= 0.01) return;

    // Ambient floating contact shadow beneath badge
    final sCenter = cam.project(0.0, halfH + 0.34, depth + 0.10);
    final sw = halfW * 2.15 * scalePx * sCenter.s;
    final sh = 0.28 * scalePx * sCenter.s;
    final shadowRect = Rect.fromCenter(
      center: sCenter.offset,
      width: sw * 1.24,
      height: sh * 2.30,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(
          colors: useDarkGlow
              ? [
                  const Color(0xFFA855F7).withValues(alpha: 0.38 * alpha),
                  AppColors.swarvaSky.withValues(alpha: 0.18 * alpha),
                  AppColors.swarvaSky.withValues(alpha: 0.0),
                ]
              : [
                  AppColors.swarvaSky.withValues(alpha: 0.24 * alpha),
                  AppColors.swarvaSkyLight.withValues(alpha: 0.09 * alpha),
                  AppColors.swarvaSky.withValues(alpha: 0.0),
                ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(shadowRect),
    );

    Path buildContourPath(double zOff) {
      final path = Path();
      final r = math.min(cornerR, math.min(halfW, halfH));
      const steps = 8;
      final corners = [
        [halfW - r, -halfH + r, -math.pi / 2.0, 0.0],
        [halfW - r, halfH - r, 0.0, math.pi / 2.0],
        [-halfW + r, halfH - r, math.pi / 2.0, math.pi],
        [-halfW + r, -halfH + r, math.pi, math.pi * 1.5],
      ];
      bool first = true;
      for (final c in corners) {
        final cx0 = c[0];
        final cy0 = c[1];
        final a0 = c[2];
        final a1 = c[3];
        for (int i = 0; i <= steps; i++) {
          final a = _lerp(a0, a1, i / steps);
          final p = cam.project(cx0 + math.cos(a) * r, cy0 + math.sin(a) * r, zOff);
          if (first) {
            path.moveTo(p.x, p.y);
            first = false;
          } else {
            path.lineTo(p.x, p.y);
          }
        }
      }
      path.close();
      return path;
    }

    // Extruded porcelain/glass side slices (back to front)
    const layers = 8;
    final slicePaint = Paint()..isAntiAlias = true;
    for (int i = layers; i >= 1; i--) {
      final f = i / layers;
      final shade = _lerp(245, useDarkGlow ? 162 : 204, f).round();
      final bShift = _lerp(255, useDarkGlow ? 212 : 236, f).round();
      slicePaint.color = Color.fromARGB(
        (255 * alpha).round(),
        (shade - 8).clamp(0, 255),
        (shade + 4).clamp(0, 255),
        bShift.clamp(0, 255),
      );
      canvas.drawPath(buildContourPath(depth * f), slicePaint);
    }

    // Crisp white front face
    final frontPath = buildContourPath(0.0);
    final tl = cam.project(-halfW, -halfH, 0.0).offset;
    final br = cam.project(halfW, halfH, 0.0).offset;
    final gradRect = Rect.fromPoints(tl, br);
    canvas.drawPath(
      frontPath,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: alpha),
            const Color(0xFFF9FCFF).withValues(alpha: alpha),
            const Color(0xFFEEF6FE).withValues(alpha: alpha),
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(gradRect),
    );

    // Subtle luminous sky-blue bevel rim
    canvas.drawPath(
      frontPath,
      Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = (useDarkGlow ? const Color(0xFFC4E7FF) : const Color(0xFFBAE6FD))
            .withValues(alpha: (useDarkGlow ? 0.85 : 0.90) * alpha),
    );

    // Sweeping specular glass sheen during morph
    canvas.save();
    canvas.clipPath(frontPath);
    final sheenPos = _lerp(-1.5, 1.8, _easeInOutCubic(morphT));
    final sp0 = cam.project(sheenPos - 0.65, -halfH - 0.4, 0.0).offset;
    final sp1 = cam.project(sheenPos + 0.65, halfH + 0.4, 0.0).offset;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          colors: [
            AppColors.swarvaSkyLight.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: 0.55 * alpha),
            const Color(0xFFBAE6FD).withValues(alpha: 0.32 * alpha),
            Colors.white.withValues(alpha: 0.55 * alpha),
            AppColors.swarvaSkyLight.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.45, 0.50, 0.56, 1.0],
        ).createShader(Rect.fromPoints(sp0, sp1)),
    );
    canvas.restore();
  }

  void _draw3DTube({
    required Canvas canvas,
    required _CameraProjector cam,
    required List<_Vec3> pts,
    required double baseRadiusPx,
    required Color colorMain,
    required Color colorEdge,
    required double shadowAlpha,
    required double specAlpha,
    double alpha = 1.0,
  }) {
    if (pts.length < 2 || alpha <= 0.01) return;

    double sumS = 0.0;
    final pShadow = Path();
    final pBack = Path();
    final pMid = Path();
    final pFront = Path();
    final pSpec = Path();

    for (int i = 0; i < pts.length; i++) {
      final pt = pts[i];
      final sh = cam.project(pt.x + 0.03, pt.y + 0.07, pt.z + 0.09);
      final bk = cam.project(pt.x, pt.y, pt.z + 0.058);
      final md = cam.project(pt.x, pt.y, pt.z + 0.025);
      final fr = cam.project(pt.x, pt.y, pt.z);
      final sp = cam.project(pt.x - 0.012, pt.y - 0.018, pt.z - 0.014);
      sumS += fr.s;

      if (i == 0) {
        pShadow.moveTo(sh.x, sh.y);
        pBack.moveTo(bk.x, bk.y);
        pMid.moveTo(md.x, md.y);
        pFront.moveTo(fr.x, fr.y);
        pSpec.moveTo(sp.x, sp.y);
      } else {
        pShadow.lineTo(sh.x, sh.y);
        pBack.lineTo(bk.x, bk.y);
        pMid.lineTo(md.x, md.y);
        pFront.lineTo(fr.x, fr.y);
        pSpec.lineTo(sp.x, sp.y);
      }
    }

    final avgS = sumS / pts.length;
    final w = math.max(1.5, baseRadiusPx * 2.0 * avgS);

    final paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (shadowAlpha > 0.0) {
      paint
        ..color = const Color(0xFF0E74A4).withValues(alpha: shadowAlpha * alpha)
        ..strokeWidth = w * 1.18;
      canvas.drawPath(pShadow, paint);
    }

    paint
      ..color = colorEdge.withValues(alpha: alpha)
      ..strokeWidth = w * 1.04;
    canvas.drawPath(pBack, paint);

    paint
      ..color = const Color(0xFF182233).withValues(alpha: alpha)
      ..strokeWidth = w;
    canvas.drawPath(pMid, paint);

    paint
      ..color = colorMain.withValues(alpha: alpha)
      ..strokeWidth = w * 0.96;
    canvas.drawPath(pFront, paint);

    if (specAlpha > 0.0) {
      paint
        ..color = const Color(0xFFBAE6FD).withValues(alpha: specAlpha * alpha)
        ..strokeWidth = math.max(1.0, w * 0.24);
      canvas.drawPath(pSpec, paint);
    }
  }

  void _draw3DJack({
    required Canvas canvas,
    required _CameraProjector cam,
    required _Vec3 anchor,
    required double angleRad,
    required double scale,
    required double alpha,
  }) {
    if (alpha <= 0.01) return;
    final cosA = math.cos(angleRad);
    final sinA = math.sin(angleRad);

    _Vec3 toWorld(double u, double v, [double zL = 0.0]) => _Vec3(
          anchor.x + (u * cosA - v * sinA) * scale,
          anchor.y + (u * sinA + v * cosA) * scale,
          anchor.z + zL,
        );

    void drawBox({
      required double u0,
      required double u1,
      required double halfV,
      required double zDepth,
      required List<Color> frontColors,
      required Color sideColor,
      Color? shadowColor,
    }) {
      final p0 = cam.projectVec(toWorld(u0, -halfV)).offset;
      final p1 = cam.projectVec(toWorld(u1, -halfV)).offset;
      final p2 = cam.projectVec(toWorld(u1, halfV)).offset;
      final p3 = cam.projectVec(toWorld(u0, halfV)).offset;

      final b0 = cam.projectVec(toWorld(u0, -halfV, zDepth)).offset;
      final b1 = cam.projectVec(toWorld(u1, -halfV, zDepth)).offset;
      final b2 = cam.projectVec(toWorld(u1, halfV, zDepth)).offset;
      final b3 = cam.projectVec(toWorld(u0, halfV, zDepth)).offset;

      if (shadowColor != null) {
        final s0 = cam.projectVec(toWorld(u0 + 0.02, -halfV + 0.055, zDepth + 0.06)).offset;
        final s1 = cam.projectVec(toWorld(u1 + 0.02, -halfV + 0.055, zDepth + 0.06)).offset;
        final s2 = cam.projectVec(toWorld(u1 + 0.02, halfV + 0.055, zDepth + 0.06)).offset;
        final s3 = cam.projectVec(toWorld(u0 + 0.02, halfV + 0.055, zDepth + 0.06)).offset;
        final sp = Path()..addPolygon([s0, s1, s2, s3], true);
        canvas.drawPath(sp, Paint()..color = shadowColor.withValues(alpha: shadowColor.a * alpha));
      }

      canvas.drawPath(
        Path()..addPolygon([b0, b1, b2, b3], true),
        Paint()..color = sideColor.withValues(alpha: alpha),
      );

      final frontPath = Path()..addPolygon([p0, p1, p2, p3], true);
      final bounds = frontPath.getBounds();
      canvas.drawPath(
        frontPath,
        Paint()
          ..isAntiAlias = true
          ..shader = LinearGradient(
            begin: Alignment(
              bounds.width == 0 ? 0 : ((p0.dx - bounds.center.dx) / (bounds.width / 2)),
              bounds.height == 0 ? 0 : ((p0.dy - bounds.center.dy) / (bounds.height / 2)),
            ),
            end: Alignment(
              bounds.width == 0 ? 0 : ((p3.dx - bounds.center.dx) / (bounds.width / 2)),
              bounds.height == 0 ? 0 : ((p3.dy - bounds.center.dy) / (bounds.height / 2)),
            ),
            colors: frontColors.map((c) => c.withValues(alpha: alpha)).toList(),
            stops: const [0.0, 0.32, 0.75, 1.0],
          ).createShader(bounds),
      );
    }

    const sh = Color(0x210E74A4);
    const darkGrad = [Color(0xFF2D3A4F), Color(0xFF0B0F17), Color(0xFF06080D), Color(0xFF1E293B)];
    const ringGrad = [Color(0xFF475569), Color(0xFF0E141F), Color(0xFF0B0F17), Color(0xFF334155)];
    const accentGrad = [Color(0xFF38BDF8), Color(0xFF7DD3FC), Color(0xFF0EA5E9), Color(0xFF0284C7)];

    // Collar strain-relief
    drawBox(u0: -0.02, u1: 0.05, halfV: 0.055, zDepth: 0.045, frontColors: darkGrad, sideColor: const Color(0xFF1E293B), shadowColor: sh);
    // Barrel housing
    drawBox(u0: 0.03, u1: 0.255, halfV: 0.115, zDepth: 0.068, frontColors: darkGrad, sideColor: const Color(0xFF1C2536), shadowColor: sh);
    // Luminous sky-blue accent grip band
    drawBox(u0: 0.075, u1: 0.095, halfV: 0.105, zDepth: -0.006, frontColors: accentGrad, sideColor: AppColors.swarvaBlack);
    // Sleeve
    drawBox(u0: 0.275, u1: 0.345, halfV: 0.052, zDepth: 0.046, frontColors: ringGrad, sideColor: const Color(0xFF334155), shadowColor: sh);
    // Ring
    drawBox(u0: 0.372, u1: 0.435, halfV: 0.052, zDepth: 0.046, frontColors: ringGrad, sideColor: const Color(0xFF334155), shadowColor: sh);

    // Rounded conical TRS tip
    final tBaseL = cam.projectVec(toWorld(0.460, -0.054)).offset;
    final tMidL = cam.projectVec(toWorld(0.505, -0.060)).offset;
    final tTip = cam.projectVec(toWorld(0.558, 0.0)).offset;
    final tMidR = cam.projectVec(toWorld(0.505, 0.060)).offset;
    final tBaseR = cam.projectVec(toWorld(0.460, 0.054)).offset;

    final tbL = cam.projectVec(toWorld(0.460, -0.054, 0.044)).offset;
    final tbT = cam.projectVec(toWorld(0.558, 0.0, 0.044)).offset;
    final tbR = cam.projectVec(toWorld(0.460, 0.054, 0.044)).offset;

    final tipBack = Path()
      ..moveTo(tbL.dx, tbL.dy)
      ..quadraticBezierTo(tbT.dx, tbT.dy - 3, tbT.dx, tbT.dy)
      ..quadraticBezierTo(tbT.dx, tbT.dy + 3, tbR.dx, tbR.dy)
      ..close();
    canvas.drawPath(tipBack, Paint()..color = const Color(0xFF334155).withValues(alpha: alpha));

    final tipFront = Path()
      ..moveTo(tBaseL.dx, tBaseL.dy)
      ..lineTo(tMidL.dx, tMidL.dy)
      ..quadraticBezierTo(tTip.dx, tTip.dy - 2, tTip.dx, tTip.dy)
      ..quadraticBezierTo(tTip.dx, tTip.dy + 2, tMidR.dx, tMidR.dy)
      ..lineTo(tBaseR.dx, tBaseR.dy)
      ..close();
    canvas.drawPath(
      tipFront,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          colors: [
            const Color(0xFF475569).withValues(alpha: alpha),
            AppColors.swarvaBlack.withValues(alpha: alpha),
            const Color(0xFF1E293B).withValues(alpha: alpha),
          ],
          stops: const [0.0, 0.38, 1.0],
        ).createShader(tipFront.getBounds()),
    );

    // Chrome glint along barrel ridge
    final g0 = cam.projectVec(toWorld(0.05, -0.068, -0.01)).offset;
    final g1 = cam.projectVec(toWorld(0.24, -0.068, -0.01)).offset;
    canvas.drawLine(
      g0,
      g1,
      Paint()
        ..color = AppColors.swarvaSkyPale.withValues(alpha: 0.65 * alpha)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  void _draw3DDot({
    required Canvas canvas,
    required _CameraProjector cam,
    required _Vec3 pos,
    required double radiusWorld,
    required double scalePx,
    required double blueMix,
    required double glowStrength,
    required double alpha,
  }) {
    if (alpha <= 0.01) return;
    final p = cam.projectVec(pos);
    final r = math.max(2.0, radiusWorld * scalePx * p.s);

    // Ambient halo
    if (glowStrength > 0.01) {
      final haloR = r * (2.6 + glowStrength * 1.4);
      final haloRect = Rect.fromCircle(center: p.offset, radius: haloR);
      canvas.drawCircle(
        p.offset,
        haloR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              AppColors.swarvaSky.withValues(alpha: 0.48 * glowStrength * alpha),
              AppColors.swarvaSkyLight.withValues(alpha: 0.18 * glowStrength * alpha),
              AppColors.swarvaSky.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(haloRect),
      );
    }

    // Contact shadow onto badge
    final sp = cam.project(pos.x + 0.03, pos.y + 0.065, pos.z + 0.08);
    canvas.drawCircle(
      sp.offset,
      r * 1.08,
      Paint()..color = const Color(0xFF0E74A4).withValues(alpha: 0.18 * alpha),
    );

    // 3D sphere shading interpolating sky-blue -> obsidian black
    final cr = _lerp(11, 14, blueMix).round();
    final cg = _lerp(15, 165, blueMix).round();
    final cb = _lerp(23, 233, blueMix).round();
    final lr = _lerp(56, 125, blueMix).round();
    final lg = _lerp(72, 211, blueMix).round();
    final lb = _lerp(98, 252, blueMix).round();

    final sphereRect = Rect.fromCircle(center: p.offset, radius: r);
    canvas.drawCircle(
      p.offset,
      r,
      Paint()
        ..isAntiAlias = true
        ..shader = RadialGradient(
          center: const Alignment(-0.34, -0.34),
          radius: 0.95,
          colors: [
            Color.fromARGB((255 * alpha).round(), lr, lg, lb),
            Color.fromARGB((255 * alpha).round(), cr, cg, cb),
            Color.fromARGB(
              (255 * alpha).round(),
              math.max(4, cr - 8),
              math.max(7, cg - 30),
              math.max(12, cb - 38),
            ),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(sphereRect),
    );

    // Specular glint
    canvas.save();
    canvas.translate(p.x - r * 0.32, p.y - r * 0.34);
    canvas.rotate(-0.6);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.56, height: r * 0.32),
      Paint()..color = Colors.white.withValues(alpha: 0.62 * alpha),
    );
    canvas.restore();
  }

  void _drawPulseRing({
    required Canvas canvas,
    required _CameraProjector cam,
    required _Vec3 center,
    required double radius,
    required double zTilt,
    required Color color,
    required double alpha,
    required double strokeWidth,
  }) {
    if (alpha <= 0.01) return;
    final path = Path();
    const segs = 48;
    for (int i = 0; i <= segs; i++) {
      final a = (i / segs) * math.pi * 2.0;
      final p = cam.project(
        center.x + math.cos(a) * radius,
        center.y + math.sin(a) * radius * (1.0 - zTilt * 0.35),
        center.z + math.sin(a) * radius * zTilt,
      );
      if (i == 0) {
        path.moveTo(p.x, p.y);
      } else {
        path.lineTo(p.x, p.y);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = color.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant Swarva3DSplashPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.idleClock != idleClock ||
        oldDelegate.dragYaw != dragYaw ||
        oldDelegate.dragPitch != dragPitch ||
        oldDelegate.useDarkGlow != useDarkGlow;
  }
}

class _Vec3 {
  final double x;
  final double y;
  final double z;
  const _Vec3(this.x, this.y, this.z);
}

class _ProjectedPoint {
  final double x;
  final double y;
  final double z;
  final double s;
  const _ProjectedPoint(this.x, this.y, this.z, this.s);
  Offset get offset => Offset(x, y);
}

class _CameraProjector {
  final double _cyaw;
  final double _syaw;
  final double _cp;
  final double _sp;
  final double dist;
  final double scalePx;
  final Offset center;

  _CameraProjector({
    required double yaw,
    required double pitch,
    required this.dist,
    required this.scalePx,
    required this.center,
  })  : _cyaw = math.cos(yaw),
        _syaw = math.sin(yaw),
        _cp = math.cos(pitch),
        _sp = math.sin(pitch);

  _ProjectedPoint projectVec(_Vec3 v) => project(v.x, v.y, v.z);

  _ProjectedPoint project(double x, double y, double z) {
    final x1 = x * _cyaw + z * _syaw;
    final z1 = -x * _syaw + z * _cyaw;
    final y2 = y * _cp - z1 * _sp;
    final z2 = y * _sp + z1 * _cp;
    final persp = dist / (dist + z2);
    return _ProjectedPoint(
      center.dx + x1 * scalePx * persp,
      center.dy + y2 * scalePx * persp,
      z2,
      persp,
    );
  }
}

class _SwarvaLetter {
  final double cx;
  final List<List<Offset>> strokes;
  const _SwarvaLetter({required this.cx, required this.strokes});
}

class _AmbientParticle {
  final double baseX;
  final double baseY;
  final double baseZ;
  final double radius;
  final double speed;
  final double phase;
  final int variant;
  const _AmbientParticle({
    required this.baseX,
    required this.baseY,
    required this.baseZ,
    required this.radius,
    required this.speed,
    required this.phase,
    required this.variant,
  });
}
