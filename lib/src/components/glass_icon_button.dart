import 'package:flutter/material.dart';

import '../glass_scope.dart';
import '../glass_types.dart';
import '../motion.dart';
import '../press.dart';
import 'button_size.dart';
import 'component_utils.dart';

/// A glass Material 3 Expressive icon button: a circle at [GlassIconButtonWidth.standard],
/// a pill when narrow or wide. Pressing squishes the shape into
/// [PressShape]'s rounded rect and scales it up about its center.
class GlassIconButton extends StatefulWidget {
  const GlassIconButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.size = GlassButtonSize.medium,
    this.width = GlassIconButtonWidth.standard,
    this.containerColor,
    this.contentColor,
    this.tintAlpha = 0.75,
    this.appearance,
    this.semanticLabel,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final GlassButtonSize size;
  final GlassIconButtonWidth width;

  /// Tint color; defaults to the theme's primaryContainer.
  final Color? containerColor;

  /// Icon color; defaults to the theme's onPrimaryContainer.
  final Color? contentColor;
  final double tintAlpha;
  final GlassAppearance? appearance;
  final String? semanticLabel;

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton> with TickerProviderStateMixin {
  late final PressSprings _springs = PressSprings(
    this,
    pressStiffness: 300.0,
    pressDampingRatio: 0.8,
    squishStiffness: 800.0,
    squishDampingRatio: 0.85,
  );

  @override
  void dispose() {
    _springs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color container = widget.containerColor ?? scheme.primaryContainer;
    final Color content = widget.contentColor ?? scheme.onPrimaryContainer;
    final GlassAppearance appearance = widget.appearance ?? buttonGlassAppearance(widget.size);
    final double w = iconButtonWidthFor(widget.size, widget.width);
    final double h = widget.size.height;
    final double iconSize = iconButtonIconSizeFor(widget.size);

    return AnimatedBuilder(
      animation: _springs,
      builder: (BuildContext context, Widget? _) {
        final double scale = PressShape.scale(_springs.press.value);
        final double squish = _springs.squish.value.clamp(0.0, 1.2);
        // GlassElement multiplies radii by scale, so divide here to land on
        // the exact rest and pressed corners.
        final double corner = glassLerp(h / 2.0, PressShape.corner(h), squish) / scale;
        return GlassPressable(
          onTap: widget.onPressed,
          enabled: widget.onPressed != null,
          onPressedChanged: _springs.setPressed,
          semanticLabel: widget.semanticLabel,
          excludeChildSemantics: widget.semanticLabel != null,
          child: SizedBox(
            width: w,
            height: h,
            child: GlassElement(
              corners: GlassCorners.all(corner),
              tint: container.withTint(widget.tintAlpha),
              scale: scale,
              appearance: appearance,
              child: Center(
                child: Transform.scale(
                  scale: scale,
                  child: IconTheme(
                    data: IconThemeData(color: content, size: iconSize),
                    child: SizedBox(
                      width: iconSize,
                      height: iconSize,
                      child: Center(child: widget.child),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
