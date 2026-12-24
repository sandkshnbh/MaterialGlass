import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../glass_scope.dart';
import '../glass_types.dart';
import '../motion.dart';
import '../press.dart';
import 'component_utils.dart';
import 'glass_fab_size.dart';

/// Colors for [GlassFabMenu].
@immutable
class GlassFabMenuColors {
  const GlassFabMenuColors({
    required this.fabContainerColor,
    required this.fabContentColor,
    required this.closeContainerColor,
    required this.closeContentColor,
    required this.itemContainerColor,
    required this.itemContentColor,
  });

  final Color fabContainerColor;
  final Color fabContentColor;
  final Color closeContainerColor;
  final Color closeContentColor;
  final Color itemContainerColor;
  final Color itemContentColor;
}

/// One action in a [GlassFabMenu]. Pass items nearest the FAB first.
@immutable
class GlassFabMenuItem {
  const GlassFabMenuItem({required this.icon, required this.label, this.onTap});

  /// Usually an [Icon] without its own color; the menu tints it.
  final Widget icon;
  final String label;
  final VoidCallback? onTap;
}

/// Defaults for [GlassFabMenu].
abstract final class GlassFabMenuDefaults {
  static const int maxItems = 6;
  static const double closeButtonSize = 56.0;
  static const double closeButtonCorner = 28.0;
  static const double closeIconSize = 20.0;
  static const double itemHeight = 56.0;
  static const double itemCorner = 28.0;
  static const double itemLeadingPadding = 24.0;
  static const double itemTrailingPadding = 24.0;
  static const double itemIconSize = 24.0;
  static const double itemIconLabelSpacing = 8.0;
  static const double closeButtonGap = 8.0;
  static const double itemGap = 4.0;
  static const double travelMergeRadius = 60.0;
  static const double shrinkDelay = 0.35;
  static const double widenDelay = 0.6;
  static const double contentFadeEnd = 0.2;
  static const int staggerDelayMillis = 40;
  static const double tintAlpha = 0.75;
  static const double expansionStiffness = 140.0;

  static final GlassAppearance appearance = const GlassAppearance().sizedFor(itemHeight);

  static GlassFabMenuColors primaryColors(ColorScheme scheme) {
    return GlassFabMenuColors(
      fabContainerColor: scheme.primaryContainer,
      fabContentColor: scheme.onPrimaryContainer,
      closeContainerColor: scheme.primary,
      closeContentColor: scheme.onPrimary,
      itemContainerColor: scheme.primaryContainer,
      itemContentColor: scheme.onPrimaryContainer,
    );
  }

  static GlassFabMenuColors secondaryColors(ColorScheme scheme) {
    return GlassFabMenuColors(
      fabContainerColor: scheme.secondaryContainer,
      fabContentColor: scheme.onSecondaryContainer,
      closeContainerColor: scheme.secondary,
      closeContentColor: scheme.onSecondary,
      itemContainerColor: scheme.secondaryContainer,
      itemContentColor: scheme.onSecondaryContainer,
    );
  }

  static GlassFabMenuColors tertiaryColors(ColorScheme scheme) {
    return GlassFabMenuColors(
      fabContainerColor: scheme.tertiaryContainer,
      fabContentColor: scheme.onTertiaryContainer,
      closeContainerColor: scheme.tertiary,
      closeContentColor: scheme.onTertiary,
      itemContainerColor: scheme.tertiaryContainer,
      itemContentColor: scheme.onTertiaryContainer,
    );
  }
}

/// A glass FAB that expands upward into a vertical menu of glass pills.
///
/// The FAB morphs into a 56dp close circle anchored to its top-end corner and
/// turns its add icon into a close cross; items bead out of it bottom-first,
/// traveling as circles before widening into labelled pills. While open,
/// pressing an item squishes and grows it; sliding the finger across the
/// stack sweeps the press and releasing activates the item under the finger.
class GlassFabMenu extends StatefulWidget {
  const GlassFabMenu({
    super.key,
    required this.expanded,
    required this.onExpandedChange,
    required this.items,
    this.colors,
    this.fabSize = GlassFabSize.medium,
    this.appearance,
    this.travelMergeRadius = GlassFabMenuDefaults.travelMergeRadius,
    this.tintAlpha = GlassFabMenuDefaults.tintAlpha,
    this.staggerDelayMillis = GlassFabMenuDefaults.staggerDelayMillis,
    this.expansionStiffness = GlassFabMenuDefaults.expansionStiffness,
    this.fabIconBuilder,
  });

  final bool expanded;
  final ValueChanged<bool> onExpandedChange;
  final List<GlassFabMenuItem> items;
  final GlassFabMenuColors? colors;
  final GlassFabSize fabSize;
  final GlassAppearance? appearance;
  final double travelMergeRadius;
  final double tintAlpha;
  final int staggerDelayMillis;
  final double expansionStiffness;
  final Widget Function(BuildContext context, double progress)? fabIconBuilder;

  @override
  State<GlassFabMenu> createState() => _GlassFabMenuState();
}

class _GlassFabMenuState extends State<GlassFabMenu> with TickerProviderStateMixin {
  final GlassGroup _group = GlassGroup(mergeRadius: 0.0);
  late final SpringValue _checked = SpringValue(this, initial: widget.expanded ? 1.0 : 0.0);
  late final PressSprings _fabPress = PressSprings(
    this,
    pressStiffness: 320.0,
    pressDampingRatio: 0.8,
    shoveStiffness: 60.0,
    shoveDampingRatio: 0.45,
    squishStiffness: 800.0,
    squishDampingRatio: 0.85,
  );
  final List<SpringValue> _itemExpansions = <SpringValue>[];
  final List<PressSprings> _itemPresses = <PressSprings>[];
  Listenable? _animation;
  int _epoch = 0;

  int get _itemCount => math.min(widget.items.length, GlassFabMenuDefaults.maxItems);

  // Regions in the widget's local coordinates, updated during build.
  Rect _fabRect = Rect.zero;
  List<Rect> _itemRects = <Rect>[];
  List<double> _itemExpansionValues = <double>[];

  int? _activeItem;
  bool _fabActive = false;

  @override
  void initState() {
    super.initState();
    _createControllers(initial: true);
  }

  void _createControllers({required bool initial}) {
    for (final SpringValue v in _itemExpansions) {
      v.dispose();
    }
    for (final PressSprings p in _itemPresses) {
      p.dispose();
    }
    _itemExpansions.clear();
    _itemPresses.clear();
    final double start = widget.expanded ? 1.0 : 0.0;
    for (int i = 0; i < _itemCount; i++) {
      _itemExpansions.add(SpringValue(this, initial: start));
      _itemPresses.add(_makeItemPress());
    }
    _animation = Listenable.merge(<Listenable>[
      _checked,
      _fabPress,
      for (int i = 0; i < _itemExpansions.length; i++) ...<Listenable>[_itemExpansions[i], _itemPresses[i]],
    ]);
  }

  PressSprings _makeItemPress() {
    return PressSprings(
      this,
      pressStiffness: 320.0,
      pressDampingRatio: 0.8,
      shoveStiffness: 60.0,
      shoveDampingRatio: 0.45,
      squishStiffness: 800.0,
      squishDampingRatio: 0.85,
    );
  }

  @override
  void didUpdateWidget(covariant GlassFabMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _activeItem = null;
      _fabActive = false;
      // Rebuild the controllers for the new item count.
      _createControllers(initial: true);
      if (widget.expanded) {
        for (final SpringValue v in _itemExpansions) {
          v.snapTo(1.0);
        }
        _checked.snapTo(1.0);
      }
    }
    if (oldWidget.expanded != widget.expanded) {
      _runExpansion();
    }
  }

  void _runExpansion() {
    final bool expanded = widget.expanded;
    final int epoch = ++_epoch;
    final double target = expanded ? 1.0 : 0.0;
    final double damping = expanded ? 0.55 : 1.0;
    _checked.animateTo(target, stiffness: widget.expansionStiffness, dampingRatio: damping);
    final int count = _itemExpansions.length;
    for (int i = 0; i < count; i++) {
      final int order = expanded ? i : (count - 1 - i);
      final SpringValue expansion = _itemExpansions[i];
      final bool waiting = (expansion.value - (1.0 - target)).abs() < 0.05;
      final int delayMs = waiting ? order * math.max(0, widget.staggerDelayMillis) : 0;
      if (delayMs <= 0) {
        expansion.animateTo(target, stiffness: widget.expansionStiffness, dampingRatio: damping);
      } else {
        Future<void>.delayed(Duration(milliseconds: delayMs), () {
          if (!mounted || epoch != _epoch) return;
          expansion.animateTo(target, stiffness: widget.expansionStiffness, dampingRatio: damping);
        });
      }
    }
  }

  @override
  void dispose() {
    _checked.dispose();
    _fabPress.dispose();
    for (final SpringValue v in _itemExpansions) {
      v.dispose();
    }
    for (final PressSprings p in _itemPresses) {
      p.dispose();
    }
    super.dispose();
  }

  int? _hitItem(Offset local) {
    if (!widget.expanded) return null;
    for (int i = 0; i < _itemRects.length; i++) {
      if (i < _itemExpansionValues.length && _itemExpansionValues[i] > 0.82 && _itemRects[i].contains(local)) {
        return i;
      }
    }
    return null;
  }

  void _releaseActive() {
    if (_activeItem != null) {
      _itemPresses[_activeItem!].setPressed(false);
      _activeItem = null;
    }
    if (_fabActive) {
      _fabPress.setPressed(false);
      _fabActive = false;
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    final Offset p = event.localPosition;
    final int? hit = _hitItem(p);
    if (hit != null) {
      _activeItem = hit;
      _itemPresses[hit].setPressed(true);
      return;
    }
    if (_fabRect.contains(p)) {
      _fabActive = true;
      _fabPress.setPressed(true);
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (_activeItem == null) return;
    final Offset p = event.localPosition;
    final int? hit = _hitItem(p);
    if (hit != _activeItem) {
      _itemPresses[_activeItem!].setPressed(false);
      _activeItem = hit;
      if (hit != null) {
        _itemPresses[hit].setPressed(true);
        HapticFeedback.selectionClick();
      }
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    final Offset p = event.localPosition;
    final int? active = _activeItem;
    final bool fabActive = _fabActive;
    _releaseActive();
    if (active != null) {
      final int? hit = _hitItem(p);
      if (hit == active && active < widget.items.length) {
        widget.items[active].onTap?.call();
      }
    } else if (fabActive && _fabRect.contains(p)) {
      _toggleFromTap();
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _releaseActive();
  }

  void _toggleFromTap() {
    HapticFeedback.selectionClick();
    widget.onExpandedChange(!widget.expanded);
  }

  double _measureLabel(BuildContext context, String text, TextStyle style) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      textScaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
    )..layout();
    final double width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final GlassFabMenuColors colors = widget.colors ?? GlassFabMenuDefaults.primaryColors(scheme);
    final GlassAppearance appearance = widget.appearance ?? GlassFabMenuDefaults.appearance;
    final int count = _itemCount;
    if (_itemExpansions.length != count) {
      // Keeps the widget safe if a parent mutates its item list in place.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _createControllers(initial: true);
          if (widget.expanded) {
            for (final SpringValue v in _itemExpansions) {
              v.snapTo(1.0);
            }
            _checked.snapTo(1.0);
          }
        });
      });
    }

    final TextStyle labelStyle = (Theme.of(context).textTheme.titleMedium ?? const TextStyle(fontSize: 16, fontWeight: FontWeight.w500));
    final List<double> fullWidths = <double>[];
    for (int i = 0; i < count; i++) {
      final double textWidth = _measureLabel(context, widget.items[i].label, labelStyle);
      // TextPainter uses the ambient scaler through the same textScaler above;
      // clamp so a very long label still fits a phone screen.
      final double natural =
          GlassFabMenuDefaults.itemLeadingPadding +
          GlassFabMenuDefaults.itemIconSize +
          GlassFabMenuDefaults.itemIconLabelSpacing +
          textWidth +
          GlassFabMenuDefaults.itemTrailingPadding;
      fullWidths.add(math.max(GlassFabMenuDefaults.itemHeight, natural));
    }

    return AnimatedBuilder(
      animation: _animation!,
      builder: (BuildContext context, Widget? _) {
        final double fabBase = widget.fabSize.containerSize;
        final double slot = fabBase;
        const double itemHeight = GlassFabMenuDefaults.itemHeight;
        const double itemGap = GlassFabMenuDefaults.itemGap;
        const double closeGap = GlassFabMenuDefaults.closeButtonGap;
        final double stackHeight = count == 0
            ? 0.0
            : closeGap + itemHeight + (count - 1) * (itemHeight + itemGap);
        final double fabTop = stackHeight;
        final double maxItemWidth = fullWidths.isEmpty ? 0.0 : fullWidths.reduce(math.max);
        final double menuWidth = math.max(slot, maxItemWidth);
        final double menuHeight = fabTop + slot;

        final double pRaw = _checked.value;
        final double pcc = pRaw.clamp(0.0, 1.0);
        final double currentFabSize = math.max(1.0, glassLerp(fabBase, GlassFabMenuDefaults.closeButtonSize, pRaw));
        final double fabSquish = _fabPress.squish.value.clamp(0.0, 1.2);
        final double fabPressVal = math.max(0.0, _fabPress.press.value);
        final double fabPressScale = PressShape.scale(fabPressVal);
        final double fabRestCorner = glassLerp(widget.fabSize.corner, GlassFabMenuDefaults.closeButtonCorner, pRaw);
        final double fabPressedCorner = PressShape.corner(glassLerp(fabBase, GlassFabMenuDefaults.closeButtonSize, pcc));
        final double fabCornerActual = glassLerp(fabRestCorner, fabPressedCorner, fabSquish);
        final Color fabTint = Color.lerp(colors.fabContainerColor, colors.closeContainerColor, pcc)!;
        final Color fabContent = Color.lerp(colors.fabContentColor, colors.closeContentColor, pcc)!;
        final double fabIconSize = glassLerp(widget.fabSize.iconSize, GlassFabMenuDefaults.closeIconSize, pcc);
        final double fabLeft = menuWidth - currentFabSize;
        _fabRect = Rect.fromLTWH(menuWidth - currentFabSize, fabTop, currentFabSize, currentFabSize);

        final List<Rect> itemRects = List<Rect>.filled(count, Rect.zero);
        final List<double> expansionValues = List<double>.filled(count, 0.0);
        final List<Widget> itemWidgets = <Widget>[];
        double floor = fabTop - closeGap;
        for (int i = 0; i < count; i++) {
          final double fullWidth = fullWidths[i];
          final double restTop = floor - itemHeight;
          floor = restTop - itemGap;
          final double e = i < _itemExpansions.length ? _itemExpansions[i].value : 0.0;
          expansionValues[i] = e;
          final double ePos = math.max(0.0, e);
          final double top = fabTop + ePos * (restTop - fabTop);
          final double widen = ((e - GlassFabMenuDefaults.widenDelay) / (1.0 - GlassFabMenuDefaults.widenDelay)).clamp(0.0, 1.0);
          final double width = glassLerp(itemHeight, fullWidth, widen);
          final double left = menuWidth - width;
          final double collapse = 1.0 - e;
          final double shrink = ((collapse - GlassFabMenuDefaults.shrinkDelay) / (1.0 - GlassFabMenuDefaults.shrinkDelay)).clamp(0.0, 1.0);
          final double baseScale = (1.0 - shrink).clamp(0.0, 1.0);
          final double contentAlpha = (1.0 - collapse / GlassFabMenuDefaults.contentFadeEnd).clamp(0.0, 1.0);
          final double travel = (4.0 * e * collapse).clamp(0.0, 1.0);
          final PressSprings press = i < _itemPresses.length ? _itemPresses[i] : _itemPresses.last;
          final double pressVal = math.max(0.0, press.press.value);
          final double pressScale = PressShape.scale(pressVal);
          final double squish = press.squish.value.clamp(0.0, 1.2);
          final double cornerTarget = glassLerp(GlassFabMenuDefaults.itemCorner, PressShape.corner(itemHeight), squish);
          final double cornerForGlass = cornerTarget / pressScale;
          final Rect rect = Rect.fromLTWH(left, top, math.max(0.0, width), itemHeight);
          itemRects[i] = rect;

          final GlassFabMenuItem item = widget.items[i];
          final Widget row = Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox.square(
                dimension: GlassFabMenuDefaults.itemIconSize,
                child: Center(child: item.icon),
              ),
              const SizedBox(width: GlassFabMenuDefaults.itemIconLabelSpacing),
              Text(
                item.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: labelStyle.copyWith(color: colors.itemContentColor),
              ),
            ],
          );
          final Widget content = Padding(
            padding: const EdgeInsetsDirectional.only(
              start: GlassFabMenuDefaults.itemLeadingPadding,
              end: GlassFabMenuDefaults.itemTrailingPadding,
            ),
            child: row,
          );

          final bool itemActive = widget.expanded && e > 0.82;
          itemWidgets.add(
            Positioned(
              left: left,
              top: top,
              width: math.max(0.0, width),
              height: itemHeight,
              child: Semantics(
                button: true,
                enabled: itemActive,
                label: itemActive ? item.label : null,
                onTap: itemActive ? item.onTap : null,
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  child: GlassElement(
                    corners: GlassCorners.all(cornerForGlass),
                    tint: colors.itemContainerColor.withTint(widget.tintAlpha),
                    group: _group,
                    scale: baseScale * pressScale,
                    appearance: appearance,
                    mergeRadius: widget.travelMergeRadius * travel,
                    child: Opacity(
                      opacity: contentAlpha,
                      child: OverflowBox(
                        alignment: AlignmentDirectional.centerEnd,
                        minWidth: fullWidth,
                        maxWidth: fullWidth,
                        minHeight: itemHeight,
                        maxHeight: itemHeight,
                        child: IconTheme(
                          data: IconThemeData(color: colors.itemContentColor, size: GlassFabMenuDefaults.itemIconSize),
                          child: DefaultTextStyle.merge(style: labelStyle.copyWith(color: colors.itemContentColor), child: content),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        _itemRects = itemRects;
        _itemExpansionValues = expansionValues;

        final Widget fabIconWidget = widget.fabIconBuilder != null
            ? widget.fabIconBuilder!(context, pRaw)
            : Transform.rotate(
                angle: math.pi / 4.0 * pRaw,
                child: const Icon(Icons.add),
              );

        final Widget fabGlass = GlassElement(
          corners: GlassCorners.all(fabCornerActual / fabPressScale),
          tint: fabTint.withTint(widget.tintAlpha),
          group: _group,
          scale: fabPressScale,
          appearance: appearance,
          child: Center(
            child: IconTheme(
              data: IconThemeData(color: fabContent, size: fabIconSize),
              child: SizedBox.square(
                dimension: fabIconSize,
                child: Center(child: fabIconWidget),
              ),
            ),
          ),
        );
        final Widget fabWidget = FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (ActivateIntent intent) {
                _toggleFromTap();
                return null;
              },
            ),
          },
          child: Semantics(
            button: true,
            label: widget.expanded ? 'Close menu' : 'Open menu',
            onTap: _toggleFromTap,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              child: fabGlass,
            ),
          ),
        );

        return SizedBox(
          width: menuWidth,
          height: menuHeight,
          child: Listener(
            behavior: HitTestBehavior.deferToChild,
            onPointerDown: _onPointerDown,
            onPointerMove: _onPointerMove,
            onPointerUp: _onPointerUp,
            onPointerCancel: _onPointerCancel,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                ...itemWidgets,
                Positioned(
                  left: fabLeft,
                  top: fabTop,
                  width: currentFabSize,
                  height: currentFabSize,
                  child: fabWidget,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
