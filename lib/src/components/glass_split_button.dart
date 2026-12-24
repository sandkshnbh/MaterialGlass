import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../flex_layout.dart';
import '../glass_scope.dart';
import '../glass_types.dart';
import '../motion.dart';
import '../press.dart';
import 'button_size.dart';
import 'component_utils.dart';

/// Container and content colors for [GlassSplitButton]. A transparent
/// container leaves the glass clear.
@immutable
class GlassSplitButtonColors {
  const GlassSplitButtonColors({
    required this.leadingContainerColor,
    required this.leadingContentColor,
    required this.trailingContainerColor,
    required this.trailingContentColor,
    required this.checkedTrailingContainerColor,
    required this.checkedTrailingContentColor,
  });

  final Color leadingContainerColor;
  final Color leadingContentColor;
  final Color trailingContainerColor;
  final Color trailingContentColor;
  final Color checkedTrailingContainerColor;
  final Color checkedTrailingContentColor;
}

/// Defaults for [GlassSplitButton], matching the MaterialGlass button family.
abstract final class GlassSplitButtonDefaults {
  static const double gap = 4.0;
  static const double shoveStiffness = 150.0;
  static const double shoveDamping = 0.9;
  static const double checkedDamping = 0.9;
  static const double tintAlpha = 0.75;
  static const double checkedStateLayerAlpha = 0.12;
  static const double collapseMergeRadius = 12.0;
  static const double checkedStiffness = 400.0;

  static GlassAppearance appearance(GlassButtonSize size) => buttonGlassAppearance(size);

  static EdgeInsetsGeometry leadingContentPadding(GlassButtonSize size) {
    return EdgeInsetsDirectional.only(start: size.leadingStartPadding, end: size.leadingEndPadding);
  }

  static EdgeInsetsGeometry trailingContentPadding(GlassButtonSize size) {
    return EdgeInsets.symmetric(horizontal: size.trailingPadding);
  }

  static Color checkedOver(Color container, Color content) {
    return Color.alphaBlend(content.withValues(alpha: checkedStateLayerAlpha), container);
  }

  /// One primary family: primaryContainer at rest and primary for the active
  /// trailing side.
  static GlassSplitButtonColors primaryColors(ColorScheme scheme) {
    return GlassSplitButtonColors(
      leadingContainerColor: scheme.primaryContainer,
      leadingContentColor: scheme.onPrimaryContainer,
      trailingContainerColor: scheme.primaryContainer,
      trailingContentColor: scheme.onPrimaryContainer,
      checkedTrailingContainerColor: scheme.primary,
      checkedTrailingContentColor: scheme.onPrimary,
    );
  }

  static GlassSplitButtonColors elevatedColors(
    ColorScheme scheme, {
    Color? containerColor,
    Color? contentColor,
    Color? checkedContainerColor,
    Color? checkedContentColor,
  }) {
    final Color container = containerColor ?? scheme.surfaceContainerLow;
    final Color content = contentColor ?? scheme.primary;
    return _flatColors(
      container,
      content,
      checkedContainerColor ?? checkedOver(container, content),
      checkedContentColor ?? content,
    );
  }

  static GlassSplitButtonColors filledColors(
    ColorScheme scheme, {
    Color? containerColor,
    Color? contentColor,
    Color? checkedContainerColor,
    Color? checkedContentColor,
  }) {
    final Color container = containerColor ?? scheme.primary;
    final Color content = contentColor ?? scheme.onPrimary;
    return _flatColors(
      container,
      content,
      checkedContainerColor ?? checkedOver(container, content),
      checkedContentColor ?? content,
    );
  }

  static GlassSplitButtonColors tonalColors(
    ColorScheme scheme, {
    Color? containerColor,
    Color? contentColor,
    Color? checkedContainerColor,
    Color? checkedContentColor,
  }) {
    final Color container = containerColor ?? scheme.secondaryContainer;
    final Color content = contentColor ?? scheme.onSecondaryContainer;
    return _flatColors(
      container,
      content,
      checkedContainerColor ?? checkedOver(container, content),
      checkedContentColor ?? content,
    );
  }

  static GlassSplitButtonColors outlinedColors(
    ColorScheme scheme, {
    Color? contentColor,
    Color? checkedContainerColor,
    Color? checkedContentColor,
  }) {
    final Color content = contentColor ?? scheme.onSurfaceVariant;
    return GlassSplitButtonColors(
      leadingContainerColor: Colors.transparent,
      leadingContentColor: content,
      trailingContainerColor: Colors.transparent,
      trailingContentColor: content,
      checkedTrailingContainerColor: checkedContainerColor ?? checkedOver(Colors.transparent, content),
      checkedTrailingContentColor: checkedContentColor ?? content,
    );
  }

  static BoxBorder outlinedBorder(ColorScheme scheme) {
    return Border.all(color: scheme.outlineVariant, width: 1.0);
  }

  /// M3's chevron: points down, turns 180 degrees while checked.
  static Widget chevron({required double progress, required double size, required Color color}) {
    return Transform.rotate(
      angle: math.pi * progress,
      child: Icon(Icons.keyboard_arrow_down, size: size, color: color),
    );
  }

  static GlassSplitButtonColors _flatColors(Color container, Color content, Color checkedContainer, Color checkedContent) {
    return GlassSplitButtonColors(
      leadingContainerColor: container,
      leadingContentColor: content,
      trailingContainerColor: container,
      trailingContentColor: content,
      checkedTrailingContainerColor: checkedContainer,
      checkedTrailingContentColor: checkedContent,
    );
  }
}

/// Builds the trailing slot's content. Receives the checked spring progress
/// (0 collapsed, 1 checked, can overshoot slightly) and the interpolated
/// content color.
typedef GlassSplitTrailingBuilder = Widget Function(BuildContext context, double progress, Color color);

/// A two-piece glass split button: a leading action and a trailing toggle
/// separated by a seam, in one [GlassGroup].
///
/// Pressing either side squishes it, scales it up and trades space with the
/// other side so the row's width stays put. Toggling morphs the trailing
/// piece between a flat inner edge and a full circle, shifting its tint to
/// the checked color and rotating the chevron 180 degrees.
///
/// The trailing side is a slot: the default chevron, or custom content such
/// as a month label that carries the selected state.
class GlassSplitButton extends StatefulWidget {
  const GlassSplitButton({
    super.key,
    required this.onLeadingClick,
    required this.checked,
    required this.onCheckedChange,
    this.size = GlassButtonSize.medium,
    this.colors,
    this.border,
    this.appearance,
    this.gap = GlassSplitButtonDefaults.gap,
    this.tintAlpha = GlassSplitButtonDefaults.tintAlpha,
    this.checkedStiffness = GlassSplitButtonDefaults.checkedStiffness,
    this.icon,
    this.label,
    this.trailingBuilder,
    this.trailingSemanticLabel = 'More options',
    this.trailingStateLabel,
    this.leadingPadding,
    this.trailingPadding,
    this.semanticLabel,
    this.enabled = true,
    this.collapse = 0.0,
  });

  final VoidCallback? onLeadingClick;
  final bool checked;
  final ValueChanged<bool> onCheckedChange;
  final GlassButtonSize size;

  /// Defaults to [GlassSplitButtonDefaults.primaryColors].
  final GlassSplitButtonColors? colors;
  final BoxBorder? border;
  final GlassAppearance? appearance;
  final double gap;
  final double tintAlpha;
  final double checkedStiffness;
  final Widget? icon;
  final String? label;

  /// Custom trailing content (for example a label). Receives the checked
  /// animation progress. Defaults to a chevron in an icon box.
  final GlassSplitTrailingBuilder? trailingBuilder;

  /// Accessible label for the trailing toggle. Set to null to omit it.
  final String? trailingSemanticLabel;

  /// Accessible state description for the trailing toggle, given [checked].
  /// Defaults to Expanded / Collapsed.
  final String Function(bool checked)? trailingStateLabel;

  /// Padding around the leading content. Defaults to the M3 leading padding
  /// for [size].
  final EdgeInsetsGeometry? leadingPadding;

  /// Padding around the trailing content. Defaults to the M3 trailing padding
  /// for [size].
  final EdgeInsetsGeometry? trailingPadding;

  final String? semanticLabel;
  final bool enabled;

  /// 0 = normal split button; 1 = the leading side has collapsed away and
  /// the trailing side has become a wide pill. Values in between animate.
  final double collapse;

  @override
  State<GlassSplitButton> createState() => _GlassSplitButtonState();
}

class _GlassSplitButtonState extends State<GlassSplitButton> with TickerProviderStateMixin {
  final GlassGroup _group = GlassGroup(mergeRadius: 0.0);
  late final SpringValue _checked = SpringValue(this, initial: widget.checked ? 1.0 : 0.0);
  late final PressSprings _leading = PressSprings(
    this,
    pressStiffness: 300.0,
    pressDampingRatio: 0.85,
    shoveStiffness: GlassSplitButtonDefaults.shoveStiffness,
    shoveDampingRatio: GlassSplitButtonDefaults.shoveDamping,
    squishStiffness: 800.0,
    squishDampingRatio: 0.85,
  );
  late final PressSprings _trailing = PressSprings(
    this,
    pressStiffness: 300.0,
    pressDampingRatio: 0.85,
    shoveStiffness: GlassSplitButtonDefaults.shoveStiffness,
    shoveDampingRatio: GlassSplitButtonDefaults.shoveDamping,
    squishStiffness: 800.0,
    squishDampingRatio: 0.85,
  );
  late final Listenable _animation = Listenable.merge(<Listenable>[_checked, _leading, _trailing]);

  @override
  void didUpdateWidget(covariant GlassSplitButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checked != widget.checked) {
      _checked.animateTo(
        widget.checked ? 1.0 : 0.0,
        stiffness: widget.checkedStiffness,
        dampingRatio: GlassSplitButtonDefaults.checkedDamping,
      );
    }
  }

  @override
  void dispose() {
    _checked.dispose();
    _leading.dispose();
    _trailing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final GlassSplitButtonColors colors = widget.colors ?? GlassSplitButtonDefaults.primaryColors(scheme);
    final GlassAppearance appearance = widget.appearance ?? GlassSplitButtonDefaults.appearance(widget.size);
    final GlassButtonSize size = widget.size;
    final TextStyle labelStyle = glassButtonTextStyle(context, size, colors.leadingContentColor);
    final double collapsedWidth = iconButtonWidthFor(size, GlassIconButtonWidth.wide);
    final EdgeInsetsGeometry leadingPadding = widget.leadingPadding ?? GlassSplitButtonDefaults.leadingContentPadding(size);
    final EdgeInsetsGeometry trailingPadding = widget.trailingPadding ?? GlassSplitButtonDefaults.trailingContentPadding(size);
    final String trailingValue = widget.trailingStateLabel != null
        ? widget.trailingStateLabel!(widget.checked)
        : (widget.checked ? 'Expanded' : 'Collapsed');

    return AnimatedBuilder(
      animation: _animation,
      builder: (BuildContext context, Widget? _) {
        final double c = _checked.value;
        final double cc = c.clamp(0.0, 1.0);
        final double k = widget.collapse.clamp(0.0, 1.0);
        final double full = size.height / 2.0;
        final double trailingInner = glassLerp(glassLerp(size.innerCorner, full, c), full, k);
        final Color trailingTintBase = Color.lerp(
          colors.trailingContainerColor,
          colors.checkedTrailingContainerColor,
          cc,
        )!;
        final Color trailingContent = Color.lerp(
          colors.trailingContentColor,
          colors.checkedTrailingContentColor,
          cc,
        )!;
        final double pressCorner = PressShape.corner(size.height);

        final double leadingSquish = _leading.squish.value.clamp(0.0, 1.2);
        final double trailingSquish = _trailing.squish.value.clamp(0.0, 1.2);
        final GlassCorners leadingCorners = GlassCorners(
          topStart: full,
          topEnd: size.innerCorner,
          bottomEnd: size.innerCorner,
          bottomStart: full,
        ).lerpTo(GlassCorners.all(pressCorner), leadingSquish);
        final GlassCorners trailingCorners = GlassCorners(
          topStart: trailingInner,
          topEnd: full,
          bottomEnd: full,
          bottomStart: trailingInner,
        ).lerpTo(GlassCorners.all(pressCorner), trailingSquish);

        final Widget leadingRow = glassContentTheme(
          color: colors.leadingContentColor,
          iconSize: size.leadingIconSize,
          textStyle: labelStyle,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (widget.icon != null)
                SizedBox(
                  width: size.leadingIconSize,
                  height: size.leadingIconSize,
                  child: Center(child: widget.icon),
                ),
              if (widget.icon != null && widget.label != null) SizedBox(width: size.iconLabelSpacing),
              if (widget.label != null)
                Flexible(child: Text(widget.label!, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
        );

        final Widget leadingChild = Opacity(
          opacity: (1.0 - k * 2.0).clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 1.0 - k,
            child: glassOutline(
              leadingCorners,
              widget.border,
              Padding(
                padding: leadingPadding,
                child: leadingRow,
              ),
            ),
          ),
        );

        final Widget trailingInnerWidget = widget.trailingBuilder != null
            ? widget.trailingBuilder!(context, c, trailingContent)
            : GlassSplitButtonDefaults.chevron(progress: c, size: size.trailingIconSize, color: trailingContent);

        final Widget trailingRow = ConstrainedBox(
          constraints: BoxConstraints(minWidth: size.trailingIconSize, minHeight: size.trailingIconSize),
          child: Center(widthFactor: 1.0, heightFactor: 1.0, child: trailingInnerWidget),
        );

        final Widget trailingChild = glassContentTheme(
          color: trailingContent,
          iconSize: size.trailingIconSize,
          textStyle: labelStyle,
          child: glassOutline(
            trailingCorners,
            widget.border,
            Padding(
              padding: trailingPadding,
              child: trailingRow,
            ),
          ),
        );

        final bool canLead = widget.enabled && k < 0.5 && widget.onLeadingClick != null;
        final bool canTrail = widget.enabled;

        return GlassCustomLayout(
          layout: (List<RenderBox> children, BoxConstraints constraints, void Function(int, BoxConstraints) layoutChild, void Function(int, Offset) placeChild) {
            final BoxConstraints loose = const BoxConstraints();
            layoutChild(0, loose);
            layoutChild(1, loose);
            final double naturalLeading = children[0].size.width;
            final double naturalTrailing = children[1].size.width;
            final double leadingPress = _leading.press.value;
            final double trailingPress = _trailing.press.value;
            final double leadingShove = _leading.shove.value;
            final double trailingShove = _trailing.shove.value;
            final PressTrade trade = pressTrade(
              press: <double>[leadingPress, trailingPress],
              shove: <double>[leadingShove, trailingShove],
              growth: <double>[PressShape.growth(naturalLeading), PressShape.growth(naturalTrailing)],
            );
            final double leadingW = math.max(0.0, naturalLeading + trade.sizes[0]);
            final double trailingNaturalNow = math.max(0.0, naturalTrailing + trade.sizes[1]);
            final double trailingW = math.max(0.0, glassLerp(trailingNaturalNow, collapsedWidth, k));
            final double leadingH = math.max(1.0, size.height * PressShape.scale(leadingPress));
            final double trailingH = math.max(1.0, size.height * PressShape.scale(trailingPress));
            final double leadingSlot = leadingW * (1.0 - k);
            final double gapSlot = widget.gap * (1.0 - k) + (trade.gaps.isNotEmpty ? trade.gaps[0] : 0.0);
            final double totalWidth = math.max(0.0, leadingSlot + gapSlot + trailingW);
            layoutChild(0, BoxConstraints.tightFor(width: leadingW, height: leadingH));
            layoutChild(1, BoxConstraints.tightFor(width: trailingW, height: trailingH));
            final double centerY = size.height / 2.0;
            placeChild(0, Offset(leadingSlot - leadingW, centerY - leadingH / 2.0));
            placeChild(1, Offset(leadingSlot + gapSlot, centerY - trailingH / 2.0));
            return Size(totalWidth, size.height);
          },
          children: <Widget>[
            GlassPressable(
              onTap: canLead ? widget.onLeadingClick : null,
              enabled: canLead,
              onPressedChanged: _leading.setPressed,
              semanticLabel: widget.semanticLabel ?? widget.label,
              excludeChildSemantics: true,
              child: GlassElement(
                corners: leadingCorners,
                tint: colors.leadingContainerColor.withTint(widget.tintAlpha),
                group: _group,
                scale: 1.0 - k,
                appearance: appearance,
                mergeRadius: GlassSplitButtonDefaults.collapseMergeRadius * k,
                child: IgnorePointer(
                  ignoring: (1.0 - k * 2.0).clamp(0.0, 1.0) <= 0.001,
                  child: leadingChild,
                ),
              ),
            ),
            GlassPressable(
              onTap: canTrail ? () => widget.onCheckedChange(!widget.checked) : null,
              enabled: canTrail,
              onPressedChanged: _trailing.setPressed,
              semanticLabel: widget.trailingSemanticLabel,
              semanticValue: trailingValue,
              selected: widget.checked,
              excludeChildSemantics: true,
              child: GlassElement(
                corners: trailingCorners,
                tint: trailingTintBase.withTint(widget.tintAlpha),
                group: _group,
                appearance: appearance,
                child: trailingChild,
              ),
            ),
          ],
        );
      },
    );
  }
}
