import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

/// Shared motion curves, durations, haptics, reduced-motion checks, and
/// accessible hover + keyboard-focus + spring-press wrapper.
abstract final class AppMotion {
  static const Duration heroTransition = Duration(milliseconds: 280);
  static const Duration microInteraction = Duration(milliseconds: 160);
  static const Duration hoverTransition = Duration(milliseconds: 180);
  static const Duration staggerInterval = Duration(milliseconds: 40);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeOutCubic = Curves.easeOutCubic;

  static const SpringDescription tactileSpring = SpringDescription(
    mass: 0.35,
    stiffness: 320,
    damping: 16,
  );

  static bool reduceMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static void tapHaptic() => HapticFeedback.selectionClick();
  static void pickupHaptic() => HapticFeedback.mediumImpact();
  static void captureHaptic() => HapticFeedback.lightImpact();
}

/// Accessible spring-physics press + Web/Desktop hover + keyboard focus wrapper
/// for Bento cards, navigation items, pills, and action buttons.
class TactileScale extends StatefulWidget {
  const TactileScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onHoverChanged,
    this.onFocusChanged,
    this.scaleDown = 0.965,
    this.hoverLift = 0.0,
    this.focusBorderRadius = 16.0,
    this.enableHaptics = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHoverChanged;
  final ValueChanged<bool>? onFocusChanged;
  final double scaleDown;
  final double hoverLift;
  final double focusBorderRadius;
  final bool enableHaptics;
  final String? semanticLabel;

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

  bool _hovered = false;
  bool _focused = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (AppMotion.reduceMotion(context)) {
      _controller.value = target;
      return;
    }
    final simulation = SpringSimulation(
      AppMotion.tactileSpring,
      _controller.value,
      target,
      0,
    );
    _controller.animateWith(simulation);
  }

  void _triggerTap() {
    if (widget.onTap == null) return;
    if (widget.enableHaptics) AppMotion.tapHaptic();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final reduced = AppMotion.reduceMotion(context);
    final liftY = (enabled && _hovered && !reduced) ? widget.hoverLift : 0.0;
    final focusColor = Theme.of(context).colorScheme.primary;

    Widget content = AnimatedContainer(
      duration: reduced ? Duration.zero : AppMotion.hoverTransition,
      curve: AppMotion.easeOutCubic,
      transform: Matrix4.translationValues(0, liftY, 0),
      foregroundDecoration: _focused
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(widget.focusBorderRadius),
              border: Border.all(color: focusColor, width: 2),
            )
          : null,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value.clamp(0.0, 1.0);
          final scale = reduced ? 1.0 : 1.0 - (t * (1.0 - widget.scaleDown));
          final opacity = 1.0 - (t * 0.08);
          return Opacity(
            opacity: opacity,
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: widget.child,
      ),
    );

    content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _animateTo(1.0) : null,
      onTapUp: enabled
          ? (_) {
              _animateTo(0.0);
              _triggerTap();
            }
          : null,
      onTapCancel: enabled ? () => _animateTo(0.0) : null,
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              _animateTo(0.0);
              AppMotion.pickupHaptic();
              widget.onLongPress?.call();
            },
      child: content,
    );

    if (enabled) {
      content = FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (hover) {
          if (_hovered != hover) {
            setState(() => _hovered = hover);
            widget.onHoverChanged?.call(hover);
          }
        },
        onShowFocusHighlight: (focus) {
          if (_focused != focus) {
            setState(() => _focused = focus);
            widget.onFocusChanged?.call(focus);
          }
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _triggerTap();
              return null;
            },
          ),
        },
        child: content,
      );
    }

    if (widget.semanticLabel != null) {
      content = Semantics(
        button: enabled,
        label: widget.semanticLabel,
        child: content,
      );
    }

    return content;
  }
}

/// Alias for [TactileScale] used across cards, docks, and rows.
typedef SpringTactile = TactileScale;
