import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The press geometry every glass piece shares: pressing squishes the piece
/// into one even rounded rect and scales it up by [scaleFactor] (1.12).
class PressShape {
  PressShape._();

  /// How much a fully pressed piece scales up.
  static const double scaleFactor = 1.12;

  static const List<(double, double)> _steps = <(double, double)>[
    (32.0, 8.0),
    (40.0, 12.0),
    (56.0, 16.0),
    (64.0, 16.0),
    (96.0, 20.0),
    (136.0, 24.0),
  ];

  /// How far a side [length] long grows when fully pressed.
  static double growth(double length) => length * (scaleFactor - 1.0);

  /// How much bigger a piece is at [press] (0 rest, 1 pressed; undershoot is
  /// ignored).
  static double scale(double press) => 1.0 + math.max(0.0, press) * (scaleFactor - 1.0);

  /// The corner a piece [height] tall presses into.
  static double corner(double height) {
    if (height <= _steps.first.$1) return _steps.first.$2;
    for (int i = 1; i < _steps.length; i++) {
      final (double h1, double c1) = _steps[i];
      if (height <= h1) {
        final (double h0, double c0) = _steps[i - 1];
        final double t = (height - h0) / (h1 - h0);
        return c0 + (c1 - c0) * t;
      }
    }
    return _steps.last.$2;
  }
}

/// How presses trade space between pieces lined up along one axis, in logical
/// pixels. A pressed piece grows by its press, and each neighbor gives up its
/// share of that growth with the press's lagging shove; until the shove
/// catches up the growth eats the gap. The total length never changes.
class PressTrade {
  const PressTrade({required this.sizes, required this.gaps});

  /// Each piece's change in length along the axis.
  final List<double> sizes;

  /// Each gap's change (gap k is between pieces k and k + 1).
  final List<double> gaps;
}

/// Computes the press trade for pieces with the given per-piece [press],
/// [shove] and fully-pressed [growth].
PressTrade pressTrade({
  required List<double> press,
  required List<double> shove,
  required List<double> growth,
}) {
  final int n = press.length;
  final List<double> p = List<double>.generate(n, (int i) => math.max(0.0, press[i]));
  final List<double> share = List<double>.generate(n, (int i) {
    final int neighbors = (i > 0 ? 1 : 0) + (i < n - 1 ? 1 : 0);
    return neighbors == 0 ? 0.0 : growth[i] / neighbors;
  });
  final List<double> sizes = List<double>.generate(n, (int i) {
    double s = p[i] * growth[i];
    if (i > 0) s -= shove[i - 1] * share[i - 1];
    if (i < n - 1) s -= shove[i + 1] * share[i + 1];
    return s;
  });
  final List<double> gaps = List<double>.generate(
    math.max(0, n - 1),
    (int k) => -(p[k] - shove[k]) * share[k] - (p[k + 1] - shove[k + 1]) * share[k + 1],
  );
  return PressTrade(sizes: sizes, gaps: gaps);
}

/// A pressable glass surface: pointer press feedback (no ripple), tap
/// activation, keyboard Enter/Space activation, a visible keyboard focus ring,
/// and button semantics.
class GlassPressable extends StatefulWidget {
  const GlassPressable({
    super.key,
    this.onTap,
    this.onPressedChanged,
    this.enabled = true,
    this.semanticLabel,
    this.semanticValue,
    this.selected,
    this.excludeChildSemantics = false,
    required this.child,
  });

  final VoidCallback? onTap;
  final ValueChanged<bool>? onPressedChanged;
  final bool enabled;
  final String? semanticLabel;
  final String? semanticValue;
  final bool? selected;

  /// Hide semantics of the child (for icon-only pieces with a label).
  final bool excludeChildSemantics;
  final Widget child;

  @override
  State<GlassPressable> createState() => _GlassPressableState();
}

class _GlassPressableState extends State<GlassPressable> {
  bool _focused = false;
  bool _pressed = false;

  void _sendPressed(bool value) {
    if (_pressed == value) return;
    _pressed = value;
    widget.onPressedChanged?.call(value);
  }

  void _activate() {
    if (widget.enabled && widget.onTap != null) widget.onTap!.call();
  }

  @override
  void didUpdateWidget(covariant GlassPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!widget.enabled || widget.onTap == null) && _pressed) {
      // Release after this build: _sendPressed notifies the owner's springs.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && (!widget.enabled || widget.onTap == null)) _sendPressed(false);
      });
    }
  }

  @override
  void dispose() {
    if (_pressed) _pressed = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool active = widget.enabled && widget.onTap != null;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    Widget content = Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: active ? (_) => _sendPressed(true) : null,
      onPointerUp: active ? (_) => _sendPressed(false) : null,
      onPointerCancel: active ? (_) => _sendPressed(false) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: active ? _activate : null,
        child: widget.child,
      ),
    );
    if (_focused && active) {
      content = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999.0),
          border: Border.all(color: scheme.primary, width: 2.5),
        ),
        child: content,
      );
    }
    if (widget.excludeChildSemantics) {
      content = ExcludeSemantics(child: content);
    }
    content = FocusableActionDetector(
      enabled: active,
      mouseCursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onShowFocusHighlight: (bool value) {
        if (_focused != value) setState(() => _focused = value);
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (ActivateIntent intent) {
            _activate();
            return null;
          },
        ),
      },
      child: content,
    );
    return Semantics(
      button: true,
      enabled: active,
      selected: widget.selected,
      label: widget.semanticLabel,
      value: widget.semanticValue,
      onTap: active ? _activate : null,
      child: content,
    );
  }
}
