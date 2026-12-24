import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../flex_layout.dart';
import '../glass_scope.dart';
import '../glass_types.dart';
import '../motion.dart';
import '../press.dart';
import 'button_size.dart';
import 'component_utils.dart';
import 'glass_split_button.dart';

/// Rest and checked colors for [GlassButtonGroup].
@immutable
class GlassButtonGroupColors {
  const GlassButtonGroupColors({
    required this.containerColor,
    required this.contentColor,
    required this.checkedContainerColor,
    required this.checkedContentColor,
  });

  final Color containerColor;
  final Color contentColor;
  final Color checkedContainerColor;
  final Color checkedContentColor;
}

/// Defaults for [GlassButtonGroup], matching [GlassSplitButton].
abstract final class GlassButtonGroupDefaults {
  static const double gap = GlassSplitButtonDefaults.gap;
  static const double tintAlpha = GlassSplitButtonDefaults.tintAlpha;

  static GlassAppearance appearance(GlassButtonSize size) => buttonGlassAppearance(size);

  static EdgeInsets contentPadding(GlassButtonSize size) =>
      EdgeInsets.symmetric(horizontal: size.leadingStartPadding);

  static GlassButtonGroupColors primaryColors(ColorScheme scheme) {
    return GlassButtonGroupColors(
      containerColor: scheme.primaryContainer,
      contentColor: scheme.onPrimaryContainer,
      checkedContainerColor: scheme.primary,
      checkedContentColor: scheme.onPrimary,
    );
  }
}

/// Builds the content for button [index] (label, icon, or both).
typedef GlassButtonGroupItemBuilder = Widget Function(BuildContext context, int index);

/// A connected group of glass toggle buttons, styled like [GlassSplitButton]:
/// stadium-rounded on the outside, small inner corners between buttons, all
/// in one [GlassGroup]. A checked button rounds into its own pill and shifts
/// to the checked colors. Pressing one squishes and scales it, taking room
/// from its neighbors so the group never changes width.
class GlassButtonGroup extends StatefulWidget {
  const GlassButtonGroup({
    super.key,
    required this.checked,
    required this.onCheckedChange,
    required this.itemBuilder,
    this.size = GlassButtonSize.medium,
    this.colors,
    this.appearance,
    this.gap = GlassButtonGroupDefaults.gap,
    this.tintAlpha = GlassButtonGroupDefaults.tintAlpha,
    this.checkedStiffness = GlassSplitButtonDefaults.checkedStiffness,
    this.expand = false,
    this.enabled = true,
  });

  /// One entry per button.
  final List<bool> checked;

  /// Called when button [index] is toggled. The caller decides whether the
  /// group is single-select or multi-select.
  final void Function(int index, bool checked) onCheckedChange;

  final GlassButtonGroupItemBuilder itemBuilder;
  final GlassButtonSize size;

  /// Defaults to [GlassButtonGroupDefaults.primaryColors].
  final GlassButtonGroupColors? colors;
  final GlassAppearance? appearance;
  final double gap;
  final double tintAlpha;
  final double checkedStiffness;

  /// If true, fills the available width (capped by the parent's max width),
  /// sharing it equally between the buttons.
  final bool expand;
  final bool enabled;

  @override
  State<GlassButtonGroup> createState() => _GlassButtonGroupState();
}

class _GlassButtonGroupState extends State<GlassButtonGroup> with TickerProviderStateMixin {
  final GlassGroup _group = GlassGroup(mergeRadius: 0.0);
  final List<PressSprings> _presses = <PressSprings>[];
  final List<SpringValue> _checked = <SpringValue>[];
  Listenable? _animation;

  @override
  void initState() {
    super.initState();
    _createControllers();
  }

  void _createControllers() {
    _disposeControllers();
    for (int i = 0; i < widget.checked.length; i++) {
      _presses.add(
        PressSprings(
          this,
          pressStiffness: 320.0,
          pressDampingRatio: 0.8,
          shoveStiffness: 60.0,
          shoveDampingRatio: 0.45,
          squishStiffness: 800.0,
          squishDampingRatio: 0.85,
        ),
      );
      _checked.add(SpringValue(this, initial: widget.checked[i] ? 1.0 : 0.0));
    }
    _animation = Listenable.merge(<Listenable>[..._presses, ..._checked]);
  }

  void _disposeControllers() {
    for (final PressSprings press in _presses) {
      press.dispose();
    }
    for (final SpringValue value in _checked) {
      value.dispose();
    }
    _presses.clear();
    _checked.clear();
  }

  @override
  void didUpdateWidget(covariant GlassButtonGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checked.length != widget.checked.length) {
      setState(_createControllers);
    } else {
      for (int i = 0; i < widget.checked.length; i++) {
        if (oldWidget.checked[i] != widget.checked[i]) {
          _checked[i].animateTo(
            widget.checked[i] ? 1.0 : 0.0,
            stiffness: widget.checkedStiffness,
            dampingRatio: GlassSplitButtonDefaults.checkedDamping,
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final GlassButtonGroupColors colors = widget.colors ?? GlassButtonGroupDefaults.primaryColors(scheme);
    final GlassAppearance appearance = widget.appearance ?? GlassButtonGroupDefaults.appearance(widget.size);
    final GlassButtonSize size = widget.size;
    final int count = widget.checked.length;
    if (_presses.length != count) {
      // The controller list is kept in sync in didUpdateWidget; this is a
      // defensive fallback for hot reload or unusual ordering.
      return const SizedBox.shrink();
    }
    if (count == 0) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: _animation!,
      builder: (BuildContext context, Widget? _) {
        final double full = size.height / 2.0;
        final double pressedCorner = PressShape.corner(size.height);
        final List<Widget> children = <Widget>[];

        for (int i = 0; i < count; i++) {
          final double c = _checked[i].value;
          final double cc = c.clamp(0.0, 1.0);
          final double squish = _presses[i].squish.value.clamp(0.0, 1.2);
          final double inner = glassLerp(size.innerCorner, full, c);
          final bool leading = i == 0;
          final bool trailing = i == count - 1;
          final GlassCorners rest = GlassCorners(
            topStart: leading ? full : inner,
            topEnd: trailing ? full : inner,
            bottomEnd: trailing ? full : inner,
            bottomStart: leading ? full : inner,
          );
          final GlassCorners corners = rest.lerpTo(GlassCorners.all(pressedCorner), squish);
          final Color tint = Color.lerp(colors.containerColor, colors.checkedContainerColor, cc)!;
          final Color contentColor = Color.lerp(colors.contentColor, colors.checkedContentColor, cc)!;
          final TextStyle textStyle = glassButtonTextStyle(context, size, contentColor);

          final Widget content = Padding(
            padding: GlassButtonGroupDefaults.contentPadding(size),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                widget.itemBuilder(context, i),
              ],
            ),
          );

          children.add(
            GlassPressable(
              onTap: widget.enabled ? () => widget.onCheckedChange(i, !widget.checked[i]) : null,
              enabled: widget.enabled,
              selected: widget.checked[i],
              onPressedChanged: _presses[i].setPressed,
              child: GlassElement(
                corners: corners,
                tint: tint.withTint(widget.tintAlpha),
                group: _group,
                appearance: appearance,
                child: glassContentTheme(
                  color: contentColor,
                  iconSize: size.leadingIconSize,
                  textStyle: textStyle,
                  child: content,
                ),
              ),
            ),
          );
        }

        return GlassCustomLayout(
          layout: (List<RenderBox> boxes, BoxConstraints constraints, void Function(int, BoxConstraints) layoutChild, void Function(int, Offset) placeChild) {
            final BoxConstraints loose = const BoxConstraints();
            final List<double> base = List<double>.filled(count, 0.0);
            for (int i = 0; i < count; i++) {
              layoutChild(i, loose);
              base[i] = boxes[i].size.width;
            }
            final double spacing = widget.gap;
            final double totalSpacing = spacing * (count - 1);
            double targetTotal = constraints.minWidth;
            if (widget.expand && constraints.hasBoundedWidth) {
              targetTotal = math.max(targetTotal, constraints.maxWidth);
            }
            final double naturalTotal = base.fold<double>(0.0, (double a, double b) => a + b) + totalSpacing;
            final double fillWidth = targetTotal - totalSpacing;
            if (fillWidth > naturalTotal - totalSpacing) {
              final double extra = (fillWidth - (naturalTotal - totalSpacing)) / count;
              for (int i = 0; i < count; i++) {
                base[i] += extra;
              }
            }

            final List<double> widths = List<double>.from(base);
            if (count > 1) {
              for (int i = 0; i < count; i++) {
                final double t = math.max(0.0, _presses[i].press.value);
                if (t == 0.0) continue;
                final double growth = t * PressShape.growth(base[i]);
                if (i == 0) {
                  widths[1] -= growth;
                  widths[0] += growth;
                } else if (i == count - 1) {
                  widths[count - 2] -= growth;
                  widths[i] += growth;
                } else {
                  final double half = growth / 2.0;
                  widths[i - 1] -= half;
                  widths[i + 1] -= half;
                  widths[i] += growth;
                }
              }
            }

            final double height = size.height;
            final List<double> heights = List<double>.generate(
              count,
              (int i) => math.max(1.0, height * PressShape.scale(_presses[i].press.value)),
            );
            for (int i = 0; i < count; i++) {
              layoutChild(i, BoxConstraints.tightFor(width: math.max(0.0, widths[i]), height: heights[i]));
            }
            double x = 0.0;
            for (int i = 0; i < count; i++) {
              final double top = (height - heights[i]) / 2.0;
              placeChild(i, Offset(x, top));
              x += boxes[i].size.width + spacing;
            }
            final double totalWidth = math.max(0.0, x - spacing);
            return Size(totalWidth, height);
          },
          children: children,
        );
      },
    );
  }
}
