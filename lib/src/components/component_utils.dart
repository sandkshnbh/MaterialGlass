import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../glass_types.dart';
import 'button_size.dart';

/// The softer glass tuned for the 32–136dp button family.
GlassAppearance buttonGlassAppearance(GlassButtonSize size) {
  return const GlassAppearance(
    bevelWidth: 12.0,
    extrusion: 4.0,
    strength: 80.0,
    aberration: 16.0,
    blurRadius: 2.0,
  ).sizedFor(size.height);
}

/// Material 3 Expressive label style for each glass button size.
TextStyle glassButtonTextStyle(BuildContext context, GlassButtonSize size, Color color) {
  final TextTheme text = Theme.of(context).textTheme;
  final TextStyle base = switch (size) {
    GlassButtonSize.extraSmall || GlassButtonSize.small =>
      text.labelLarge ?? const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, letterSpacing: 0.1),
    GlassButtonSize.medium =>
      text.titleMedium ?? const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, letterSpacing: 0.15),
    GlassButtonSize.large =>
      text.headlineSmall ?? const TextStyle(fontSize: 24, fontWeight: FontWeight.w400),
    GlassButtonSize.extraLarge =>
      text.headlineLarge ?? const TextStyle(fontSize: 32, fontWeight: FontWeight.w400),
  };
  return base.copyWith(color: color);
}

/// Applies icon and text colors together so callers can pass plain [Icon] and
/// [Text] widgets.
Widget glassContentTheme({
  required Color color,
  required double iconSize,
  required TextStyle textStyle,
  required Widget child,
}) {
  return IconTheme(
    data: IconThemeData(color: color, size: iconSize),
    child: DefaultTextStyle(
      style: textStyle.copyWith(color: color),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      child: child,
    ),
  );
}

double glassLerp(double a, double b, double t) => lerpDouble(a, b, t) ?? a;

/// Draws an optional outline over the glass shape.
Widget glassOutline(GlassCorners corners, BoxBorder? border, Widget child) {
  if (border == null) return child;
  double clampRadius(double r) => r.isFinite ? r.clamp(0.0, 1000.0) : 0.0;
  return DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: BoxDecoration(
      borderRadius: BorderRadiusDirectional.only(
        topStart: Radius.circular(clampRadius(corners.topStart)),
        topEnd: Radius.circular(clampRadius(corners.topEnd)),
        bottomEnd: Radius.circular(clampRadius(corners.bottomEnd)),
        bottomStart: Radius.circular(clampRadius(corners.bottomStart)),
      ),
      border: border,
    ),
    child: child,
  );
}
