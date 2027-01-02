import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/swarva_3d_splash_painter.dart';

/// SWARVA Official 3D Animated Launch Splash Screen.
///
/// Morphs the S-cable 3.5mm audio jack app icon into the acoustic waveform
/// and rounded "warva" wordmark using a zero-dependency 60 FPS perspective
/// [CustomPainter]. Supports subtle touch-drag 3D tilt and respects system
/// reduced-motion settings.
class SwarvaSplashScreen extends StatefulWidget {
  /// Invoked once when the intro choreography finishes (or immediately on
  /// post-frame when reduced motion is enabled).
  final VoidCallback? onCompleted;

  /// Duration of the main 3D morph choreography.
  final Duration duration;

  /// Official Ice-White & Sky-Blue backdrop (`false`) or dark neon studio
  /// glow backdrop (`true`).
  final bool useDarkGlow;

  const SwarvaSplashScreen({
    super.key,
    this.onCompleted,
    this.duration = const Duration(milliseconds: 3100),
    this.useDarkGlow = false,
  });

  @override
  State<SwarvaSplashScreen> createState() => _SwarvaSplashScreenState();
}

class _SwarvaSplashScreenState extends State<SwarvaSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final AnimationController _ambientController;
  late final Listenable _repaintTrigger;

  bool _reduceMotion = false;
  bool _completedNotified = false;
  bool _initialized = false;

  // Interactive 3D touch tilt
  bool _isDragging = false;
  Offset _dragOrigin = Offset.zero;
  double _dragYaw = 0.0;
  double _dragPitch = 0.0;
  double _targetYaw = 0.0;
  double _targetPitch = 0.0;

  // Monotonic ambient clock in seconds (avoids wrap jump on repeat)
  Duration _lastAmbientElapsed = Duration.zero;
  double _idleClock = 0.0;

  @override
  void initState() {
    super.initState();

    _introController = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _notifyCompleted();
        }
      });

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..addListener(_onAmbientTick);

    _repaintTrigger = Listenable.merge([_introController, _ambientController]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_initialized && disable == _reduceMotion) return;

    _reduceMotion = disable;
    _initialized = true;

    if (_reduceMotion) {
      _introController.value = 1.0;
      _ambientController.stop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifyCompleted();
      });
    } else {
      if (!_introController.isAnimating && _introController.value < 1.0) {
        _introController.forward();
      }
      if (!_ambientController.isAnimating) {
        _lastAmbientElapsed = Duration.zero;
        _ambientController.repeat();
      }
    }
  }

  void _onAmbientTick() {
    final elapsed = _ambientController.lastElapsedDuration ?? Duration.zero;
    final dtMicros = (elapsed - _lastAmbientElapsed).inMicroseconds;
    _lastAmbientElapsed = elapsed;
    if (dtMicros > 0 && dtMicros < 200000) {
      _idleClock += dtMicros / 1000000.0;
    } else {
      _idleClock += 1.0 / 60.0;
    }

    // Smooth tilt easing (springs back to center once drag ends)
    final lerpRate = _isDragging ? 0.22 : 0.12;
    _dragYaw += (_targetYaw - _dragYaw) * lerpRate;
    _dragPitch += (_targetPitch - _dragPitch) * lerpRate;
  }

  void _notifyCompleted() {
    if (_completedNotified) return;
    _completedNotified = true;
    widget.onCompleted?.call();
  }

  void _onPanStart(DragStartDetails details) {
    if (_reduceMotion) return;
    _isDragging = true;
    _dragOrigin = details.localPosition;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_reduceMotion || !_isDragging) return;
    final delta = details.localPosition - _dragOrigin;
    _targetYaw = (delta.dx * 0.008).clamp(-0.75, 0.75);
    _targetPitch = (delta.dy * 0.006).clamp(-0.42, 0.42);
  }

  void _onPanEnd(DragEndDetails _) {
    _isDragging = false;
    _targetYaw = 0.0;
    _targetPitch = 0.0;
  }

  void _onPanCancel() {
    _isDragging = false;
    _targetYaw = 0.0;
    _targetPitch = 0.0;
  }

  @override
  void dispose() {
    _introController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overlayStyle = widget.useDarkGlow
        ? const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          )
        : const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.dark,
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: ColoredBox(
        color: widget.useDarkGlow ? const Color(0xFF040208) : Colors.white,
        child: Semantics(
          label: 'SWARVA',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            onPanCancel: _onPanCancel,
            child: RepaintBoundary(
              child: SizedBox.expand(
                child: AnimatedBuilder(
                  animation: _repaintTrigger,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: Swarva3DSplashPainter(
                        progress: _reduceMotion ? 1.0 : _introController.value,
                        idleClock: _reduceMotion ? 0.0 : _idleClock,
                        dragYaw: _reduceMotion ? 0.0 : _dragYaw,
                        dragPitch: _reduceMotion ? 0.0 : _dragPitch,
                        useDarkGlow: widget.useDarkGlow,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
