import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Reusable tactile press wrapper for cards, chips, and buttons.
///
/// Scales down to [pressedScale] (default `0.96`) on press, springs back on
/// release in [releaseDuration] (default `150ms`), and triggers light haptic
/// feedback when [enableHaptics] is enabled.
class PressableCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onPressedChanged;
  final double pressedScale;
  final Duration pressDuration;
  final Duration releaseDuration;
  final bool enableHaptics;
  final HitTestBehavior behavior;

  const PressableCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onPressedChanged,
    this.pressedScale = 0.96,
    this.pressDuration = const Duration(milliseconds: 80),
    this.releaseDuration = const Duration(milliseconds: 150),
    this.enableHaptics = true,
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<PressableCard> createState() => _PressableCardState();
}

class _PressableCardState extends State<PressableCard> {
  bool _isPressed = false;

  bool get _isInteractive => widget.onTap != null || widget.onLongPress != null;

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    setState(() => _isPressed = pressed);
    widget.onPressedChanged?.call(pressed);
  }

  void _handleTapDown(TapDownDetails _) {
    if (!_isInteractive) return;
    if (widget.enableHaptics) {
      HapticFeedback.lightImpact();
    }
    _setPressed(true);
  }

  void _handleTapUp(TapUpDetails _) {
    if (!_isInteractive) return;
    _setPressed(false);
  }

  void _handleTapCancel() {
    if (!_isInteractive) return;
    _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInteractive) {
      return widget.child;
    }

    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(
          end: _isPressed ? widget.pressedScale : 1.0,
        ),
        duration: _isPressed ? widget.pressDuration : widget.releaseDuration,
        curve: _isPressed ? Curves.easeOutCubic : Curves.easeOutBack,
        builder: (context, scale, child) {
          return Transform.scale(
            scale: scale,
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}
