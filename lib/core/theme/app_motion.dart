import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

/// Shared motion curves, durations, haptics, and spring-physics tactile widgets.
abstract final class AppMotion {
  static const Duration heroTransition = Duration(milliseconds: 280);
  static const Duration microInteraction = Duration(milliseconds: 160);
  static const Duration staggerInterval = Duration(milliseconds: 45);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeOutCubic = Curves.easeOutCubic;

  static const SpringDescription tactileSpring = SpringDescription(
    mass: 0.35,
    stiffness: 320,
    damping: 16,
  );

  static void tapHaptic() => HapticFeedback.selectionClick();
  static void pickupHaptic() => HapticFeedback.mediumImpact();
  static void captureHaptic() => HapticFeedback.lightImpact();
}

/// Spring-physics press-and-scale wrapper for Bento cards, pills, and buttons.
class TactileScale extends StatefulWidget {
  const TactileScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scaleDown = 0.965,
    this.enableHaptics = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleDown;
  final bool enableHaptics;

  @override
  State<TactileScale> createState() => _TactileScaleState();
}

class _TactileScaleState extends State<TactileScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    lowerBound: 0.0,
    upperBound: 1.0,
    duration: AppMotion.microInteraction,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    final simulation = SpringSimulation(
      AppMotion.tactileSpring,
      _controller.value,
      target,
      0,
    );
    _controller.animateWith(simulation);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _animateTo(1.0),
      onTapUp: (_) {
        _animateTo(0.0);
        if (widget.enableHaptics) AppMotion.tapHaptic();
        widget.onTap?.call();
      },
      onTapCancel: () => _animateTo(0.0),
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              _animateTo(0.0);
              AppMotion.pickupHaptic();
              widget.onLongPress?.call();
            },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value.clamp(0.0, 1.0);
          final scale = 1.0 - (t * (1.0 - widget.scaleDown));
          final opacity = 1.0 - (t * 0.08);
          return Opacity(
            opacity: opacity,
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Alias for [TactileScale] used in list/folder views.
typedef SpringTactile = TactileScale;
