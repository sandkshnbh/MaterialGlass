import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../glass_scope.dart';
import '../glass_types.dart';
import '../motion.dart';
import '../press.dart';
import 'component_utils.dart';
import 'glass_fab_size.dart';

/// One destination in a [GlassHorizontalFloatingToolbar]'s pill.
@immutable
class GlassToolbarDestination {
  const GlassToolbarDestination({required this.icon, required this.label});

  /// Usually an [Icon] without its own color; the toolbar tints it.
  final Widget icon;

  /// Accessible label and tooltip.
  final String label;
}

/// Colors for [GlassHorizontalFloatingToolbar].
@immutable
class GlassFloatingToolbarColors {
  const GlassFloatingToolbarColors({
    required this.toolbarContainerColor,
    required this.toolbarContentColor,
    required this.fabContainerColor,
    required this.fabContentColor,
  });

  final Color toolbarContainerColor;
  final Color toolbarContentColor;
  final Color fabContainerColor;
  final Color fabContentColor;
}

/// Defaults for [GlassHorizontalFloatingToolbar].
abstract final class GlassFloatingToolbarDefaults {
  static const double containerHeight = 80.0;
  static const double pillHeight = 64.0;
  static const double pillContentPadding = 4.0;
  static const double itemHeight = 56.0;
  static const double itemWidth = 48.0;
  static const double selectedItemWidth = 72.0;
  static const double fabGap = 8.0;
  static const double shoveStiffness = 60.0;
  static const double shoveDamping = 0.45;
  static const double travelMergeRadius = 60.0;
  static const double shrinkDelay = 0.35;
  static const double contentFadeEnd = 0.2;
  static const double tintAlpha = 0.75;
  static const double expansionStiffness = 140.0;
  static const double itemWidthStiffness = 380.0;
  static const double itemWidthDamping = 0.8;
  static const double selectionLeadingStiffness = 700.0;
  static const double selectionLeadingDamping = 0.7;
  static const double selectionTrailingStiffness = 300.0;
  static const double selectionTrailingDamping = 0.8;

  static GlassAppearance appearance(GlassFabSize fabSize) {
    return const GlassAppearance().sizedFor(math.min(pillHeight, fabSize.containerSize));
  }

  static GlassFloatingToolbarColors colors(
    ColorScheme scheme, {
    Color? toolbarContainerColor,
    Color? toolbarContentColor,
    Color? fabContainerColor,
    Color? fabContentColor,
  }) {
    return GlassFloatingToolbarColors(
      toolbarContainerColor: toolbarContainerColor ?? scheme.primaryContainer,
      toolbarContentColor: toolbarContentColor ?? scheme.onPrimaryContainer,
      fabContainerColor: fabContainerColor ?? scheme.primary,
      fabContentColor: fabContentColor ?? scheme.onPrimary,
    );
  }
}

/// Glass remake of Material 3 Expressive's horizontal floating toolbar with a
/// trailing FAB. The pill and FAB share one [GlassGroup] but stay separate
/// shapes at rest; when [showFab] changes, the FAB shoots out of (or slides
/// back into) the pill's trailing end, bridged to it mid-trip.
///
/// The selected destination sits on a solid pill that slides between items
/// with a spring. Touching and dragging across the items sweeps the selection.
class GlassHorizontalFloatingToolbar extends StatefulWidget {
  const GlassHorizontalFloatingToolbar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.showFab = true,
    this.onFabClick,
    this.colors,
    this.fabSize = GlassFabSize.baseline,
    this.appearance,
    this.tintAlpha = GlassFloatingToolbarDefaults.tintAlpha,
    this.travelMergeRadius = GlassFloatingToolbarDefaults.travelMergeRadius,
    this.expansionStiffness = GlassFloatingToolbarDefaults.expansionStiffness,
    this.recenter = true,
    this.fabIcon,
    this.selectedContainerColor,
    this.selectedContentColor,
    this.contentColor,
  });

  final List<GlassToolbarDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool showFab;
  final VoidCallback? onFabClick;

  /// Defaults to [GlassFloatingToolbarDefaults.colors].
  final GlassFloatingToolbarColors? colors;
  final GlassFabSize fabSize;
  final GlassAppearance? appearance;
  final double tintAlpha;
  final double travelMergeRadius;
  final double expansionStiffness;
  final bool recenter;

  /// Defaults to an add icon that fills the FAB's icon size.
  final Widget? fabIcon;
  final Color? selectedContainerColor;
  final Color? selectedContentColor;
  final Color? contentColor;

  @override
  State<GlassHorizontalFloatingToolbar> createState() => _GlassHorizontalFloatingToolbarState();
}

class _GlassHorizontalFloatingToolbarState extends State<GlassHorizontalFloatingToolbar> with TickerProviderStateMixin {
  final GlassGroup _group = GlassGroup(mergeRadius: 0.0);
  late final SpringValue _expansion = SpringValue(this, initial: widget.showFab ? 1.0 : 0.0);
  late final PressSprings _fabPress = PressSprings(
    this,
    pressStiffness: 300.0,
    pressDampingRatio: 0.8,
    shoveStiffness: GlassFloatingToolbarDefaults.shoveStiffness,
    shoveDampingRatio: GlassFloatingToolbarDefaults.shoveDamping,
    squishStiffness: 800.0,
    squishDampingRatio: 0.85,
  );
  final List<SpringValue> _itemWidths = <SpringValue>[];
  late final SpringValue _pillLeft;
  late final SpringValue _pillRight;
  Listenable? _animation;
  int? _sweepIndex;
  bool _pointerDown = false;
  List<double> _currentWidths = <double>[];
  int _lastSelected = 0;

  double get _pad => GlassFloatingToolbarDefaults.pillContentPadding;
  double get _itemW => GlassFloatingToolbarDefaults.itemWidth;
  double get _selectedItemW => GlassFloatingToolbarDefaults.selectedItemWidth;

  double _pillLeftTarget(int index) => _pad + index * _itemW;
  double _pillRightTarget(int index) => _pad + index * _itemW + _selectedItemW;

  @override
  void initState() {
    super.initState();
    _lastSelected = widget.selectedIndex;
    final int count = widget.destinations.length;
    for (int i = 0; i < count; i++) {
      _itemWidths.add(SpringValue(this, initial: i == _lastSelected ? 1.0 : 0.0));
    }
    final int sel = count == 0 ? -1 : _lastSelected.clamp(0, count - 1);
    _pillLeft = SpringValue(this, initial: sel < 0 ? _pad : _pillLeftTarget(sel));
    _pillRight = SpringValue(this, initial: sel < 0 ? _pad : _pillRightTarget(sel));
    _rebuildAnimation();
  }

  void _rebuildAnimation() {
    _animation = Listenable.merge(<Listenable>[_expansion, _fabPress, _pillLeft, _pillRight, ..._itemWidths]);
  }

  @override
  void didUpdateWidget(covariant GlassHorizontalFloatingToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showFab != widget.showFab) {
      _expansion.animateTo(
        widget.showFab ? 1.0 : 0.0,
        stiffness: widget.expansionStiffness,
        dampingRatio: widget.showFab ? 0.55 : 1.0,
      );
    }
    if (oldWidget.destinations.length != widget.destinations.length) {
      for (final SpringValue value in _itemWidths) {
        value.dispose();
      }
      _itemWidths.clear();
      final int count = widget.destinations.length;
      _lastSelected = count == 0 ? -1 : widget.selectedIndex.clamp(0, count - 1);
      for (int i = 0; i < count; i++) {
        _itemWidths.add(SpringValue(this, initial: i == _lastSelected ? 1.0 : 0.0));
      }
      if (_lastSelected < 0) {
        _pillLeft.snapTo(_pad);
        _pillRight.snapTo(_pad);
      } else {
        _pillLeft.snapTo(_pillLeftTarget(_lastSelected));
        _pillRight.snapTo(_pillRightTarget(_lastSelected));
      }
      _rebuildAnimation();
    }
    final int count = widget.destinations.length;
    final int newSelected = count == 0 ? -1 : widget.selectedIndex.clamp(0, count - 1);
    if (newSelected != _lastSelected && newSelected >= 0) {
      final int old = _lastSelected;
      _lastSelected = newSelected;
      for (int i = 0; i < count; i++) {
        _itemWidths[i].animateTo(
          i == newSelected ? 1.0 : 0.0,
          stiffness: GlassFloatingToolbarDefaults.itemWidthStiffness,
          dampingRatio: GlassFloatingToolbarDefaults.itemWidthDamping,
        );
      }
      if (old < 0) {
        _pillLeft.snapTo(_pillLeftTarget(newSelected));
        _pillRight.snapTo(_pillRightTarget(newSelected));
      } else {
        final bool rightward = _pillLeftTarget(newSelected) > _pillLeftTarget(old);
        final double leadingStiff = GlassFloatingToolbarDefaults.selectionLeadingStiffness;
        final double leadingDamp = GlassFloatingToolbarDefaults.selectionLeadingDamping;
        final double trailingStiff = GlassFloatingToolbarDefaults.selectionTrailingStiffness;
        final double trailingDamp = GlassFloatingToolbarDefaults.selectionTrailingDamping;
        _pillLeft.animateTo(
          _pillLeftTarget(newSelected),
          stiffness: rightward ? leadingStiff : trailingStiff,
          dampingRatio: rightward ? leadingDamp : trailingDamp,
        );
        _pillRight.animateTo(
          _pillRightTarget(newSelected),
          stiffness: rightward ? trailingStiff : leadingStiff,
          dampingRatio: rightward ? trailingDamp : leadingDamp,
        );
      }
    }
  }

  @override
  void dispose() {
    _expansion.dispose();
    _fabPress.dispose();
    for (final SpringValue value in _itemWidths) {
      value.dispose();
    }
    _pillLeft.dispose();
    _pillRight.dispose();
    super.dispose();
  }

  int? _indexAt(double x) {
    double cursor = 0.0;
    for (int i = 0; i < _currentWidths.length; i++) {
      final double w = _currentWidths[i];
      if (x >= cursor && x < cursor + w) return i;
      cursor += w;
    }
    if (_currentWidths.isNotEmpty && x >= 0.0 && x < cursor) return _currentWidths.length - 1;
    return null;
  }

  void _handlePointerDown(PointerDownEvent event) {
    _pointerDown = true;
    _sweepIndex = _indexAt(event.localPosition.dx);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_pointerDown) return;
    final int? hit = _indexAt(event.localPosition.dx);
    if (hit != null && hit != _sweepIndex) {
      _sweepIndex = hit;
      HapticFeedback.selectionClick();
      widget.onSelected(hit);
    }
  }

  void _handlePointerEnd([PointerEvent? event]) {
    _pointerDown = false;
    _sweepIndex = null;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final GlassFloatingToolbarColors colors = widget.colors ?? GlassFloatingToolbarDefaults.colors(scheme);
    final GlassAppearance appearance = widget.appearance ?? GlassFloatingToolbarDefaults.appearance(widget.fabSize);
    final Color pillColor = widget.selectedContainerColor ?? scheme.primary;
    final Color selectedIcon = widget.selectedContentColor ?? scheme.onPrimary;
    final Color baseIcon = widget.contentColor ?? colors.toolbarContentColor;
    final int count = widget.destinations.length;

    return AnimatedBuilder(
      animation: _animation!,
      builder: (BuildContext context, Widget? _) {
        const double pad = GlassFloatingToolbarDefaults.pillContentPadding;
        const double itemHeight = GlassFloatingToolbarDefaults.itemHeight;
        const double pillHeight = GlassFloatingToolbarDefaults.pillHeight;
        const double itemW = GlassFloatingToolbarDefaults.itemWidth;
        const double selectedItemW = GlassFloatingToolbarDefaults.selectedItemWidth;

        final List<double> widths = List<double>.generate(
          count,
          (int i) => math.max(0.0, itemW + (selectedItemW - itemW) * _itemWidths[i].value),
        );
        _currentWidths = widths;
        final double rowWidth = widths.fold<double>(0.0, (double a, double b) => a + b);
        final double pillNaturalWidth = rowWidth + pad * 2.0;

        final List<double> itemLefts = <double>[];
        double cursor = 0.0;
        for (final double w in widths) {
          itemLefts.add(cursor);
          cursor += w;
        }

        final double e = _expansion.value;
        final double collapse = 1.0 - e;
        final double shrink = ((collapse - GlassFloatingToolbarDefaults.shrinkDelay) / (1.0 - GlassFloatingToolbarDefaults.shrinkDelay)).clamp(0.0, 1.0);
        final double iconAlpha = (1.0 - collapse / GlassFloatingToolbarDefaults.contentFadeEnd).clamp(0.0, 1.0);
        final double travel = (4.0 * e * collapse).clamp(0.0, 1.0);
        _group.mergeRadius = widget.travelMergeRadius * travel;

        final double p = math.max(0.0, _fabPress.press.value);
        final double s = _fabPress.shove.value;
        final double squish = _fabPress.squish.value.clamp(0.0, 1.2);
        final double fabBase = widget.fabSize.containerSize;
        final double fabGrowth = PressShape.growth(fabBase);
        final double pillDisplayWidth = math.max(0.0, pillNaturalWidth - s * fabGrowth / 2.0);
        final double restRight = pillNaturalWidth + e * (GlassFloatingToolbarDefaults.fabGap + fabBase);
        final double fabLeft = restRight - fabBase - p * fabGrowth / 2.0;
        final double fabDisplay = fabBase + p * fabGrowth;
        final double containerH = math.max(GlassFloatingToolbarDefaults.containerHeight, fabBase);
        final double fabTop = (containerH - fabDisplay) / 2.0;
        final double pillTop = (containerH - pillHeight) / 2.0;
        final double totalWidth = widget.recenter
            ? math.max(pillNaturalWidth, restRight)
            : pillNaturalWidth + GlassFloatingToolbarDefaults.fabGap + fabBase;

        final double pillLeft = _pillLeft.value;
        final double pillRight = _pillRight.value;

        // The selection pill and the items live in the pill's natural
        // coordinates; when the FAB press shrinks the glass, an OverflowBox
        // keeps their layout from being crushed.
        final List<Widget> pillStackChildren = <Widget>[];
        if (count > 0 && pillRight > pillLeft) {
          pillStackChildren.add(
            Positioned(
              left: pillLeft,
              top: pad,
              width: math.max(0.0, pillRight - pillLeft),
              height: itemHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: pillColor, borderRadius: BorderRadius.circular(itemHeight / 2.0)),
              ),
            ),
          );
        }
        final List<Widget> itemWidgets = <Widget>[];
        for (int i = 0; i < count; i++) {
          final double left = itemLefts[i];
          final double w = widths[i];
          final double overlap = math.min(left + w, pillRight) - math.max(left, pillLeft);
          final double coverage = w <= 0.01 ? (i == _lastSelected ? 1.0 : 0.0) : (overlap / w).clamp(0.0, 1.0);
          final Color iconColor = Color.lerp(baseIcon, selectedIcon, coverage)!;
          final GlassToolbarDestination destination = widget.destinations[i];
          itemWidgets.add(
            SizedBox(
              width: w,
              height: itemHeight,
              child: Semantics(
                button: true,
                selected: widget.selectedIndex == i,
                label: destination.label,
                onTap: () => widget.onSelected(i),
                excludeSemantics: true,
                child: Tooltip(
                  message: destination.label,
                  waitDuration: const Duration(milliseconds: 500),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => widget.onSelected(i),
                      child: Center(
                        child: IconTheme(
                          data: IconThemeData(color: iconColor, size: 24.0),
                          child: SizedBox.square(dimension: 24.0, child: Center(child: destination.icon)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        pillStackChildren.add(
          Positioned(
            left: pad,
            top: pad,
            width: rowWidth,
            height: itemHeight,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: _handlePointerDown,
              onPointerMove: _handlePointerMove,
              onPointerUp: _handlePointerEnd,
              onPointerCancel: _handlePointerEnd,
              child: Row(mainAxisSize: MainAxisSize.min, children: itemWidgets),
            ),
          ),
        );

        final double fabCornerTarget = glassLerp(widget.fabSize.corner, PressShape.corner(fabBase), squish);
        final Widget fabWidget = ExcludeSemantics(
          excluding: !widget.showFab,
          child: IgnorePointer(
            ignoring: !widget.showFab,
            child: GlassPressable(
              onTap: widget.showFab ? widget.onFabClick : null,
              enabled: widget.showFab && widget.onFabClick != null,
              onPressedChanged: _fabPress.setPressed,
              semanticLabel: 'Add',
              excludeChildSemantics: true,
              child: GlassElement(
                corners: GlassCorners.all(fabCornerTarget),
                tint: colors.fabContainerColor.withTint(widget.tintAlpha),
                group: _group,
                scale: math.max(0.0, 1.0 - shrink),
                appearance: appearance,
                child: Opacity(
                  opacity: iconAlpha,
                  child: Center(
                    child: IconTheme(
                      data: IconThemeData(color: colors.fabContentColor, size: widget.fabSize.iconSize),
                      child: SizedBox.square(
                        dimension: widget.fabSize.iconSize,
                        child: Center(child: widget.fabIcon ?? const Icon(Icons.add)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final Widget pillWidget = GlassElement(
          corners: GlassCorners.all(pillHeight / 2.0),
          tint: colors.toolbarContainerColor.withTint(widget.tintAlpha),
          group: _group,
          appearance: appearance,
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            minWidth: pillNaturalWidth,
            maxWidth: pillNaturalWidth,
            minHeight: pillHeight,
            maxHeight: pillHeight,
            child: Stack(clipBehavior: Clip.none, children: pillStackChildren),
          ),
        );

        return SizedBox(
          width: totalWidth,
          height: containerH,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                left: fabLeft,
                top: fabTop,
                width: math.max(0.0, fabDisplay),
                height: math.max(0.0, fabDisplay),
                child: fabWidget,
              ),
              Positioned(
                left: 0.0,
                top: pillTop,
                width: pillDisplayWidth,
                height: pillHeight,
                child: pillWidget,
              ),
            ],
          ),
        );
      },
    );
  }
}
