import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

/// The appearance knobs for glass: how wide the beveled edge is, how far the
/// glass is extruded off the background, how hard that bevel bends the light
/// passing through it, how far color channels split apart (chromatic
/// aberration, in logical pixels at full refraction), and how much the backdrop
/// is blurred before it is refracted (0 = sharp).
@immutable
class GlassAppearance {
  const GlassAppearance({
    this.bevelWidth = 20.0,
    this.extrusion = 6.0,
    this.strength = 100.0,
    this.aberration = 32.0,
    this.blurRadius = 2.0,
  });

  /// Bevel width in logical pixels.
  final double bevelWidth;

  /// Extrusion height in logical pixels.
  final double extrusion;

  /// Refraction displacement multiplier.
  final double strength;

  /// Chromatic aberration split in logical pixels.
  final double aberration;

  /// Backdrop blur radius in logical pixels.
  final double blurRadius;

  /// Heights and the bevel/extrusion tuned by eye for them: split button XS,
  /// S and M, and the 96dp media controls.
  static const List<(double, double, double)> _anchors = <(double, double, double)>[
    (32.0, 6.0, 2.5),
    (40.0, 8.0, 3.0),
    (56.0, 12.0, 4.0),
    (96.0, 20.0, 6.0),
  ];

  /// This appearance with the bevel and extrusion for glass [height] tall, so
  /// every component's edge takes the same share of it.
  GlassAppearance sizedFor(double height) {
    if (height <= _anchors.first.$1) {
      return copyWith(bevelWidth: _anchors.first.$2, extrusion: _anchors.first.$3);
    }
    if (height >= _anchors.last.$1) {
      return copyWith(
        bevelWidth: _anchors.last.$2,
        extrusion: _anchors.last.$3,
      );
    }
    for (var i = 1; i < _anchors.length; i++) {
      final lo = _anchors[i - 1];
      final hi = _anchors[i];
      if (height <= hi.$1) {
        final t = (height - lo.$1) / (hi.$1 - lo.$1);
        return copyWith(
          bevelWidth: lo.$2 + (hi.$2 - lo.$2) * t,
          extrusion: lo.$3 + (hi.$3 - lo.$3) * t,
        );
      }
    }
    return this;
  }

  GlassAppearance copyWith({
    double? bevelWidth,
    double? extrusion,
    double? strength,
    double? aberration,
    double? blurRadius,
  }) {
    return GlassAppearance(
      bevelWidth: bevelWidth ?? this.bevelWidth,
      extrusion: extrusion ?? this.extrusion,
      strength: strength ?? this.strength,
      aberration: aberration ?? this.aberration,
      blurRadius: blurRadius ?? this.blurRadius,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is GlassAppearance &&
        other.bevelWidth == bevelWidth &&
        other.extrusion == extrusion &&
        other.strength == strength &&
        other.aberration == aberration &&
        other.blurRadius == blurRadius;
  }

  @override
  int get hashCode => Object.hash(bevelWidth, extrusion, strength, aberration, blurRadius);

  @override
  String toString() =>
      'GlassAppearance(bevelWidth: $bevelWidth, extrusion: $extrusion, '
      'strength: $strength, aberration: $aberration, blurRadius: $blurRadius)';
}

/// Per-corner radii of a glass rounded rect, relative to layout direction like
/// [BorderRadiusDirectional]: start/end flip in RTL. A radius past half the
/// shape's shortest side clamps, so a large value gives a stadium edge.
@immutable
class GlassCorners {
  const GlassCorners({
    required this.topStart,
    required this.topEnd,
    required this.bottomEnd,
    required this.bottomStart,
  });

  const GlassCorners.all(double radius)
      : topStart = radius,
        topEnd = radius,
        bottomEnd = radius,
        bottomStart = radius;

  /// Builds radii from physical (left/right) corners.
  const GlassCorners.only({
    double topLeft = 0.0,
    double topRight = 0.0,
    double bottomRight = 0.0,
    double bottomLeft = 0.0,
  }) : topStart = topLeft,
       topEnd = topRight,
       bottomEnd = bottomRight,
       bottomStart = bottomLeft;

  final double topStart;
  final double topEnd;
  final double bottomEnd;
  final double bottomStart;

  static const GlassCorners zero = GlassCorners.all(0.0);

  GlassCorners lerpTo(GlassCorners other, double t) {
    return GlassCorners(
      topStart: lerpDouble(topStart, other.topStart, t)!,
      topEnd: lerpDouble(topEnd, other.topEnd, t)!,
      bottomEnd: lerpDouble(bottomEnd, other.bottomEnd, t)!,
      bottomStart: lerpDouble(bottomStart, other.bottomStart, t)!,
    );
  }

  /// Resolves to physical corners in the order the shader takes them:
  /// top-left, top-right, bottom-right, bottom-left, multiplied by [scale].
  List<double> resolve(TextDirection direction, [double scale = 1.0]) {
    final ltr = direction == TextDirection.ltr;
    return <double>[
      (ltr ? topStart : topEnd) * scale,
      (ltr ? topEnd : topStart) * scale,
      (ltr ? bottomEnd : bottomStart) * scale,
      (ltr ? bottomStart : bottomEnd) * scale,
    ];
  }

  @override
  bool operator ==(Object other) {
    return other is GlassCorners &&
        other.topStart == topStart &&
        other.topEnd == topEnd &&
        other.bottomEnd == bottomEnd &&
        other.bottomStart == bottomStart;
  }

  @override
  int get hashCode => Object.hash(topStart, topEnd, bottomEnd, bottomStart);

  @override
  String toString() =>
      'GlassCorners(topStart: $topStart, topEnd: $topEnd, '
      'bottomEnd: $bottomEnd, bottomStart: $bottomStart)';
}

/// A set of glass elements that render as one merged surface. Pass the same
/// group to each element's [GlassElement.group]. Capped at 8 members per
/// batch; extra members draw on their own.
class GlassGroup {
  GlassGroup({this.mergeRadius = 24.0});

  /// How far apart members can be and still blob together, in logical pixels.
  double mergeRadius;
}

/// Scales a container color by [tintAlpha], preserving clear (alpha 0) colors.
extension GlassColorTint on Color {
  /// The glass tint for a container color: its own alpha (clear stays clear)
  /// scaled by [tintAlpha].
  Color withTint(double tintAlpha) => withValues(alpha: a * tintAlpha);
}