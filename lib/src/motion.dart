import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';

/// A physical spring animation: a value driven by a damped harmonic oscillator.
/// Uses Flutter's native [SpringSimulation], so motion feels the same on
/// Android, Linux and the web.
class SpringValue extends ChangeNotifier {
  SpringValue(TickerProvider vsync, {double initial = 0.0})
      : _controller = AnimationController.unbounded(vsync: vsync, value: initial) {
    _controller.addListener(_handleTick);
  }

  final AnimationController _controller;

  void _handleTick() => notifyListeners();

  /// Current value. Springs can overshoot past their target.
  double get value => _controller.value;

  /// Current velocity in value units per second.
  double get velocity => _controller.velocity;

  bool get isAnimating => _controller.isAnimating;

  /// Jumps to [value] without animating.
  void snapTo(double value) {
    _controller.stop();
    _controller.value = value;
  }

  /// Drives the current value to [target] with a spring of the given
  /// [stiffness] and [dampingRatio] (1 = critically damped, below 1 bounces).
  void animateTo(
    double target, {
    double stiffness = 300.0,
    double dampingRatio = 0.85,
    double mass = 1.0,
    double? velocity,
  }) {
    final SpringDescription spring = SpringDescription.withDampingRatio(
      mass: mass,
      stiffness: stiffness,
      ratio: dampingRatio <= 0.001 ? 0.001 : dampingRatio,
    );
    _controller.animateWith(
      SpringSimulation(spring, _controller.value, target, velocity ?? _controller.velocity),
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_handleTick);
    _controller.dispose();
    super.dispose();
  }
}

/// A press on a spring, a soft lagging [shove] spring used by neighboring
/// pieces to give way, and a quick [squish] spring for the corner morph.
/// This is Material 3 Expressive's press physics.
class PressSprings extends ChangeNotifier {
  PressSprings(
    TickerProvider vsync, {
    this.pressStiffness = 320.0,
    this.pressDampingRatio = 0.8,
    this.shoveStiffness = 60.0,
    this.shoveDampingRatio = 0.45,
    this.squishStiffness = 800.0,
    this.squishDampingRatio = 0.85,
  }) : press = SpringValue(vsync),
       shove = SpringValue(vsync),
       squish = SpringValue(vsync) {
    press.addListener(_tick);
    shove.addListener(_tick);
    squish.addListener(_tick);
  }

  final SpringValue press;
  final SpringValue shove;
  final SpringValue squish;
  final double pressStiffness;
  final double pressDampingRatio;
  final double shoveStiffness;
  final double shoveDampingRatio;
  final double squishStiffness;
  final double squishDampingRatio;
  bool _pressed = false;

  bool get isPressed => _pressed;

  void _tick() => notifyListeners();

  /// Starts or releases the press; may be called repeatedly.
  void setPressed(bool value) {
    if (_pressed == value) return;
    _pressed = value;
    final double target = value ? 1.0 : 0.0;
    press.animateTo(target, stiffness: pressStiffness, dampingRatio: pressDampingRatio);
    shove.animateTo(target, stiffness: shoveStiffness, dampingRatio: shoveDampingRatio);
    squish.animateTo(target, stiffness: squishStiffness, dampingRatio: squishDampingRatio);
  }

  @override
  void dispose() {
    press.dispose();
    shove.dispose();
    squish.dispose();
    super.dispose();
  }
}
