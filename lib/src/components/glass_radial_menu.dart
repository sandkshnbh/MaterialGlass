import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../glass_scope.dart';
import '../glass_types.dart';
import '../motion.dart';
import '../press.dart';
import 'component_utils.dart';

/// One action in a radial menu: an icon-only glass button with an accessible
/// label. A null [onTap] is allowed for a preview-only item.
@immutable
class GlassRadialMenuItem {
  const GlassRadialMenuItem({required this.icon, required this.label, this.onTap});

  /// Usually an [Icon] without its own color; the menu tints it.
  final Widget icon;
  final String label;
  final VoidCallback? onTap;
}

/// Colors for [GlassRadialMenu].
@immutable
class GlassRadialMenuColors {
  const GlassRadialMenuColors({
    required this.containerColor,
    required this.contentColor,
    required this.selectedContainerColor,
    required this.selectedContentColor,
    required this.anchorColor,
    this.scrimColor = const Color(0xD9000000),
  });

  final Color containerColor;
  final Color contentColor;
  final Color selectedContainerColor;
  final Color selectedContentColor;
  final Color anchorColor;

  /// Scrim color. Kept for parity with the original API; the Flutter scope
  /// paints glass above the foreground, so the default menu draws no
  /// full-screen scrim.
  final Color scrimColor;
}

/// Defaults for [GlassRadialMenu].
abstract final class GlassRadialMenuDefaults {
  static const int maxItems = 6;
  static const double itemSize = 56.0;
  static const double iconSize = 24.0;
  static const double anchorSize = 44.0;
  static const double radius = 88.0;
  static const double angleStep = 42.0;
  static const double edgeTilt = 55.0;
  static const double edgeMargin = 12.0;
  static const double selectRadius = 40.0;
  static const double releaseRadius = 58.0;
  static const double selectedScale = 1.2;
  static const double travelMergeRadius = 60.0;
  static const double shoveAngle = 6.0;
  static const double shoveSquish = 0.1;
  static const double shrinkDelay = 0.35;
  static const double contentFadeEnd = 0.2;
  static const double dismissContentFadeEnd = 0.6;
  static const int staggerDelayMillis = 30;
  static const double tintAlpha = 0.75;
  static const double anchorTintAlpha = 0.3;
  static const double liftScale = 1.18;

  static final GlassAppearance appearance = const GlassAppearance().sizedFor(anchorSize);

  static GlassRadialMenuColors colors(
    ColorScheme scheme, {
    Color? containerColor,
    Color? contentColor,
    Color? selectedContainerColor,
    Color? selectedContentColor,
    Color? anchorColor,
    Color? scrimColor,
  }) {
    return GlassRadialMenuColors(
      containerColor: containerColor ?? scheme.primaryContainer,
      contentColor: contentColor ?? scheme.onPrimaryContainer,
      selectedContainerColor: selectedContainerColor ?? scheme.primary,
      selectedContentColor: selectedContentColor ?? scheme.onPrimary,
      anchorColor: anchorColor ?? containerColor ?? scheme.primaryContainer,
      scrimColor: scrimColor ?? const Color(0xD9000000),
    );
  }
}

/// Shared state for a [GlassRadialMenu] and its [GlassRadialMenuSource]s.
/// The source opens the menu on long press and feeds the drag through
/// [open], [moveTo] and [release]; a pointer-aware caller can drive the menu
/// directly with the same methods.
class GlassRadialMenuController extends ChangeNotifier {
  _GlassRadialMenuState? _host;
  bool _open = false;
  Object? _sourceKey;
  int _selected = -1;

  /// Whether the menu is currently open (accepting a drag selection).
  bool get isOpen => _open;

  /// Key of the source that opened the menu, if any.
  Object? get sourceKey => _sourceKey;

  /// Index of the item currently under the finger, or -1.
  int get selectedIndex => _selected;

  /// 0 closed, 1 open: drives the scrim and the lifted source. Overshoots a
  /// little while opening. Listen to the controller to animate with it.
  double get progress => _host?._progressSpring.value ?? 0.0;

  /// Global bounds of the source that opened the menu, if known.
  Rect? get sourceRect => _host?._sourceRect;

  void _attach(_GlassRadialMenuState host) {
    _host = host;
    host._progressSpring.addListener(_notify);
  }

  void _detach(_GlassRadialMenuState host) {
    if (identical(_host, host)) {
      host._progressSpring.removeListener(_notify);
      _host = null;
    }
  }

  /// Opens the menu centered on [globalAnchor], which is in the coordinate
  /// space of the whole app. [sourceRect] is the optional global bounds of
  /// the source that was lifted, used by the host's lifted builder.
  void open({required Offset globalAnchor, Object? sourceKey, Rect? sourceRect}) {
    _host?._openAt(globalAnchor, sourceKey, sourceRect);
  }

  /// Feeds the current finger position (in global coordinates) to the open
  /// menu, updating the selected item.
  void moveTo(Offset globalPosition) {
    _host?._moveToGlobal(globalPosition);
  }

  /// Lifts the finger: activates the selected item, if any, and closes.
  void release([Offset? globalPosition]) {
    if (globalPosition != null) _host?._moveToGlobal(globalPosition);
    _host?._release();
  }

  /// Closes the menu without activating anything.
  void dismiss() {
    _host?._dismiss();
  }

  void _updateFromHost({required bool open, required Object? sourceKey, required int selected}) {
    _open = open;
    _sourceKey = sourceKey;
    _selected = selected;
  }

  void _notify() => notifyListeners();
}

/// Wraps content with a long-press trigger for a [GlassRadialMenu]. The same
/// press then drives the menu: slide toward an item to select it and lift to
/// run it, or lift anywhere else to close. Ordinary taps and scrolling still
/// pass through.
class GlassRadialMenuSource extends StatefulWidget {
  const GlassRadialMenuSource({
    super.key,
    required this.controller,
    required this.sourceKey,
    required this.child,
  });

  final GlassRadialMenuController controller;
  final Object sourceKey;
  final Widget child;

  @override
  State<GlassRadialMenuSource> createState() => _GlassRadialMenuSourceState();
}

class _GlassRadialMenuSourceState extends State<GlassRadialMenuSource> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (LongPressStartDetails details) {
        HapticFeedback.mediumImpact();
        Rect? rect;
        final RenderObject? object = context.findRenderObject();
        if (object is RenderBox && object.attached && object.hasSize) {
          rect = object.localToGlobal(Offset.zero) & object.size;
        }
        widget.controller.open(
          globalAnchor: details.globalPosition,
          sourceKey: widget.sourceKey,
          sourceRect: rect,
        );
      },
      onLongPressMoveUpdate: (LongPressMoveUpdateDetails details) {
        widget.controller.moveTo(details.globalPosition);
      },
      onLongPressEnd: (LongPressEndDetails details) {
        widget.controller.release(details.globalPosition);
      },
      onLongPressCancel: widget.controller.dismiss,
      child: widget.child,
    );
  }
}

class _RadialMetrics {
  const _RadialMetrics({
    required this.radius,
    required this.itemSize,
    required this.edgeMargin,
    required this.selectRadius,
    required this.releaseRadius,
  });

  final double radius;
  final double itemSize;
  final double edgeMargin;
  final double selectRadius;
  final double releaseRadius;
}

/// The host for a radial glass menu. Place it in a [Stack] filling the area
/// that should host the menu (usually the whole screen):
///
/// ```dart
/// Stack(children: [
///   content,
///   Positioned.fill(child: GlassRadialMenu(controller: menu, items: actions)),
/// ])
/// ```
///
/// Wrap each long-pressable source in [GlassRadialMenuSource] with the same
/// controller. The menu fans its items in an arc above the finger (or below
/// when there is no room above), sliding the arc inward near screen edges.
class GlassRadialMenu extends StatefulWidget {
  const GlassRadialMenu({
    super.key,
    required this.controller,
    required this.items,
    this.colors,
    this.appearance,
    this.tintAlpha = GlassRadialMenuDefaults.tintAlpha,
    this.travelMergeRadius = GlassRadialMenuDefaults.travelMergeRadius,
    this.liftedBuilder,
    this.paintBackdrop = true,
  });

  final GlassRadialMenuController controller;
  final List<GlassRadialMenuItem> items;

  /// Draws the lifted copy of the source over the scrim while the menu is
  /// open. Receives the source key passed to [GlassRadialMenuController.open].
  final Widget Function(BuildContext context, Object key)? liftedBuilder;

  /// Whether the scrim and the lifted source are painted by this widget. Set
  /// to false to paint them in a [GlassScope.underlay] instead, so they sit
  /// below the glass overlay. See [GlassRadialMenuBackdrop].
  final bool paintBackdrop;

  /// Defaults to [GlassRadialMenuDefaults.colors].
  final GlassRadialMenuColors? colors;
  final GlassAppearance? appearance;
  final double tintAlpha;
  final double travelMergeRadius;

  @override
  State<GlassRadialMenu> createState() => _GlassRadialMenuState();
}

class _GlassRadialMenuState extends State<GlassRadialMenu> with TickerProviderStateMixin {
  static const int _slots = GlassRadialMenuDefaults.maxItems;

  final GlobalKey _hostKey = GlobalKey();
  final GlassGroup _group = GlassGroup(mergeRadius: 0.0);
  late final SpringValue _progressSpring = SpringValue(this);
  late final SpringValue _anchorScale = SpringValue(this);
  late final SpringValue _dismissal = SpringValue(this);
  final List<SpringValue> _expansions = <SpringValue>[];
  final List<SpringValue> _selections = <SpringValue>[];
  final List<SpringValue> _shoves = <SpringValue>[];
  late final Listenable _animation;

  Offset _anchor = Offset.zero;
  Rect? _sourceRect;
  List<Offset> _restCenters = <Offset>[];
  Offset _arcCenter = Offset.zero;
  double _arcDirection = 1.0;
  bool _closing = false;
  int _epoch = 0;

  int get _itemCount => math.min(widget.items.length, _slots);

  @override
  void initState() {
    super.initState();
    for (int i = 0; i < _slots; i++) {
      _expansions.add(SpringValue(this));
      _selections.add(SpringValue(this));
      _shoves.add(SpringValue(this));
    }
    _animation = Listenable.merge(<Listenable>[
      _progressSpring,
      _anchorScale,
      _dismissal,
      ..._expansions,
      ..._selections,
      ..._shoves,
    ]);
    widget.controller._attach(this);
  }

  @override
  void didUpdateWidget(covariant GlassRadialMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller._detach(this);
      widget.controller._attach(this);
    }
  }

  @override
  void dispose() {
    ++_epoch;
    widget.controller._detach(this);
    _progressSpring.dispose();
    _anchorScale.dispose();
    _dismissal.dispose();
    for (final SpringValue v in _expansions) {
      v.dispose();
    }
    for (final SpringValue v in _selections) {
      v.dispose();
    }
    for (final SpringValue v in _shoves) {
      v.dispose();
    }
    _group.mergeRadius = 0.0;
    super.dispose();
  }

  RenderBox? _hostBox() {
    final RenderObject? object = _hostKey.currentContext?.findRenderObject();
    return object is RenderBox && object.attached && object.hasSize ? object : null;
  }

  Offset _globalToLocal(Offset global) {
    final RenderBox? box = _hostBox();
    if (box == null) return global;
    return box.globalToLocal(global);
  }

  _RadialMetrics _metrics() {
    return const _RadialMetrics(
      radius: GlassRadialMenuDefaults.radius,
      itemSize: GlassRadialMenuDefaults.itemSize,
      edgeMargin: GlassRadialMenuDefaults.edgeMargin,
      selectRadius: GlassRadialMenuDefaults.selectRadius,
      releaseRadius: GlassRadialMenuDefaults.releaseRadius,
    );
  }

  void _openAt(Offset globalAnchor, Object? sourceKey, Rect? sourceRect) {
    final RenderBox? box = _hostBox();
    final Size viewport = box?.size ?? (MediaQuery.maybeSizeOf(context) ?? const Size(400, 800));
    final Offset anchor = _globalToLocal(globalAnchor);
    final _RadialMetrics m = _metrics();
    final int n = _itemCount;

    // Compute the arc above (or below) the anchor, shifting to stay clear of
    // the side edges, exactly as the original radial menu does.
    final double fraction = viewport.width <= 0 ? 0.5 : (anchor.dx / viewport.width).clamp(0.0, 1.0);
    final double tilt = (0.5 - fraction) * 2.0 * GlassRadialMenuDefaults.edgeTilt;
    final double reach = m.radius + m.itemSize / 2.0 + m.edgeMargin;
    final bool up = anchor.dy - reach >= 0.0;
    final double centerDeg = up ? -90.0 + tilt : 90.0 - tilt;
    final double direction = up ? 1.0 : -1.0;
    final List<Offset> centers = <Offset>[];
    for (int i = 0; i < n; i++) {
      final double deg = centerDeg + direction * (i - (n - 1) / 2.0) * GlassRadialMenuDefaults.angleStep;
      final double rad = deg * math.pi / 180.0;
      centers.add(anchor + Offset(math.cos(rad) * m.radius, math.sin(rad) * m.radius));
    }
    double shift = 0.0;
    if (centers.isNotEmpty) {
      final double minX = m.edgeMargin + m.itemSize / 2.0;
      final double maxX = viewport.width - minX;
      final double left = centers.map((Offset c) => c.dx).reduce(math.min);
      final double right = centers.map((Offset c) => c.dx).reduce(math.max);
      if (left < minX) {
        shift = minX - left;
      } else if (right > maxX) {
        shift = maxX - right;
      }
    }
    final List<Offset> shifted = centers.map((Offset c) => c + Offset(shift, 0.0)).toList();

    final int epoch = ++_epoch;
    _closing = false;
    _anchor = anchor;
    _sourceRect = sourceRect;
    _restCenters = shifted;
    _arcCenter = anchor + Offset(shift, 0.0);
    _arcDirection = direction;

    // A fresh fan from the new anchor.
    for (int i = 0; i < _slots; i++) {
      _expansions[i].snapTo(0.0);
      _selections[i].snapTo(0.0);
      _shoves[i].snapTo(0.0);
    }
    _anchorScale.snapTo(0.0);
    _dismissal.snapTo(0.0);
    _progressSpring.animateTo(1.0, stiffness: 400.0, dampingRatio: 0.65);
    _anchorScale.animateTo(1.0, stiffness: 400.0, dampingRatio: 0.65);
    for (int i = 0; i < n; i++) {
      final int delay = i * GlassRadialMenuDefaults.staggerDelayMillis;
      if (delay == 0) {
        _expansions[i].animateTo(1.0, stiffness: 150.0, dampingRatio: 0.55);
      } else {
        Future<void>.delayed(Duration(milliseconds: delay), () {
          if (!mounted || epoch != _epoch) return;
          _expansions[i].animateTo(1.0, stiffness: 150.0, dampingRatio: 0.55);
        });
      }
    }
    widget.controller._updateFromHost(open: true, sourceKey: sourceKey, selected: -1);
    widget.controller._notify();
    if (mounted) setState(() {});
  }

  void _moveToGlobal(Offset globalPosition) {
    if (!widget.controller.isOpen) return;
    final Offset finger = _globalToLocal(globalPosition);
    final _RadialMetrics m = _metrics();
    final List<Offset> rests = _restCenters;
    int sel = widget.controller.selectedIndex;
    if (sel >= 0 && sel < rests.length && (finger - rests[sel]).distance > m.releaseRadius) {
      sel = -1;
    }
    int best = -1;
    double bestDistance = m.selectRadius;
    for (int i = 0; i < rests.length; i++) {
      final double d = (finger - rests[i]).distance;
      if (d < bestDistance) {
        best = i;
        bestDistance = d;
      }
    }
    if (best >= 0 && best != sel) {
      final double? currentDistance = (sel >= 0 && sel < rests.length) ? (finger - rests[sel]).distance : null;
      if (sel < 0 || currentDistance == null || bestDistance < currentDistance) {
        sel = best;
      }
    }
    if (sel != widget.controller.selectedIndex) {
      _applySelection(sel);
    }
  }

  void _applySelection(int selected) {
    for (int i = 0; i < _slots; i++) {
      final double target = i == selected ? 1.0 : 0.0;
      _selections[i].animateTo(target, stiffness: 500.0, dampingRatio: 0.55);
      _shoves[i].animateTo(target, stiffness: 180.0, dampingRatio: 0.45);
    }
    if (selected >= 0) HapticFeedback.selectionClick();
    widget.controller._updateFromHost(open: true, sourceKey: widget.controller.sourceKey, selected: selected);
    widget.controller._notify();
    if (mounted) setState(() {});
  }

  void _release() {
    if (!widget.controller.isOpen) return;
    final int sel = widget.controller.selectedIndex;
    if (sel >= 0 && sel < widget.items.length) {
      HapticFeedback.lightImpact();
      widget.items[sel].onTap?.call();
    }
    _close();
  }

  void _dismiss() {
    if (widget.controller.isOpen) _close();
  }

  void _close() {
    if (!widget.controller.isOpen) return;
    final int epoch = ++_epoch;
    _closing = true;
    for (int i = 0; i < _slots; i++) {
      _selections[i].animateTo(0.0, stiffness: 500.0, dampingRatio: 0.8);
    }
    _dismissal.animateTo(1.0, stiffness: 600.0, dampingRatio: 1.0);
    _anchorScale.animateTo(0.0, stiffness: 600.0, dampingRatio: 1.0);
    _progressSpring.animateTo(0.0, stiffness: 350.0, dampingRatio: 1.0);
    widget.controller._updateFromHost(open: false, sourceKey: widget.controller.sourceKey, selected: -1);
    widget.controller._notify();
    if (mounted) setState(() {});
    Future<void>.delayed(const Duration(milliseconds: 440), () {
      if (!mounted || epoch != _epoch || widget.controller.isOpen) return;
      _finishClosing();
    });
  }

  void _finishClosing() {
    _closing = false;
    _sourceRect = null;
    _restCenters = <Offset>[];
    for (int i = 0; i < _slots; i++) {
      _expansions[i].snapTo(0.0);
      _selections[i].snapTo(0.0);
      _shoves[i].snapTo(0.0);
    }
    _dismissal.snapTo(0.0);
    _anchorScale.snapTo(0.0);
    _progressSpring.snapTo(0.0);
    widget.controller._updateFromHost(open: false, sourceKey: null, selected: -1);
    widget.controller._notify();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final GlassRadialMenuColors colors = widget.colors ?? GlassRadialMenuDefaults.colors(scheme);
    final GlassAppearance appearance = widget.appearance ?? GlassRadialMenuDefaults.appearance;
    final bool active = _closing || widget.controller.isOpen;

    return SizedBox.expand(
      key: _hostKey,
      child: IgnorePointer(
        ignoring: !active,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (BuildContext context, Widget? _) {
            if (!active) return const SizedBox.expand();
            final int n = _itemCount;
            final double dismissal = _dismissal.value.clamp(0.0, 1.5);
            final double anchorScale = math.max(0.0, _anchorScale.value);
            final List<Widget> children = <Widget>[];
            final double rawProgress = _progressSpring.value;
            final double scrimAlpha = (colors.scrimColor.a * rawProgress).clamp(0.0, 1.0);

            // The scrim dims everything behind the lifted source; the glass
            // itself draws above it in the scope's overlay.
            if (widget.paintBackdrop && scrimAlpha > 0.001) {
              children.add(
                Positioned.fill(
                  child: ColoredBox(color: colors.scrimColor.withValues(alpha: scrimAlpha)),
                ),
              );
            }

            // The lifted copy of the source, scaled up over the scrim.
            final Rect? source = _sourceRect;
            final Object? liftedKey = widget.controller.sourceKey;
            if (widget.paintBackdrop && source != null && liftedKey != null && widget.liftedBuilder != null) {
              final Offset origin = _globalToLocal(Offset.zero);
              final Rect local = source.shift(-origin);
              final double lift = 1.0 + (GlassRadialMenuDefaults.liftScale - 1.0) * rawProgress;
              children.add(
                Positioned(
                  left: local.left,
                  top: local.top,
                  width: local.width,
                  height: local.height,
                  child: IgnorePointer(
                    child: Transform.scale(
                      scale: lift,
                      child: widget.liftedBuilder!(context, liftedKey),
                    ),
                  ),
                ),
              );
            }

            // The faint lens the items bead out of.
            children.add(
              Positioned(
                left: _anchor.dx - GlassRadialMenuDefaults.anchorSize / 2.0,
                top: _anchor.dy - GlassRadialMenuDefaults.anchorSize / 2.0,
                width: GlassRadialMenuDefaults.anchorSize,
                height: GlassRadialMenuDefaults.anchorSize,
                child: GlassElement(
                  corners: GlassCorners.all(GlassRadialMenuDefaults.anchorSize / 2.0),
                  tint: colors.anchorColor.withValues(alpha: GlassRadialMenuDefaults.anchorTintAlpha),
                  group: _group,
                  scale: anchorScale,
                  appearance: appearance,
                  child: const SizedBox.expand(),
                ),
              ),
            );

            for (int i = 0; i < n && i < _restCenters.length; i++) {
              final Offset rest = _restCenters[i];
              final double selectionRaw = _selections[i].value;
              final double sc = selectionRaw.clamp(0.0, 1.0);

              // Neighbors give way along the arc: next one fully, second next
              // by half, on a bouncy shove spring.
              double turn = 0.0;
              double squish = 0.0;
              for (int k = 0; k < n; k++) {
                final int apart = i - k;
                final double falloff = apart.abs() == 1 ? 1.0 : (apart.abs() == 2 ? 0.5 : 0.0);
                if (falloff == 0.0) continue;
                final double shove = _shoves[k].value * falloff;
                turn += apart.sign * shove;
                squish += shove;
              }
              final double turnRad = (_arcDirection * turn * GlassRadialMenuDefaults.shoveAngle) * math.pi / 180.0;
              final Offset fromCenter = rest - _arcCenter;
              final double cosT = math.cos(turnRad);
              final double sinT = math.sin(turnRad);
              final Offset turned = _arcCenter +
                  Offset(fromCenter.dx * cosT - fromCenter.dy * sinT, fromCenter.dx * sinT + fromCenter.dy * cosT);

              final double e = _expansions[i].value;
              final double collapse = 1.0 - e;
              final double shrink = ((collapse - GlassRadialMenuDefaults.shrinkDelay) / (1.0 - GlassRadialMenuDefaults.shrinkDelay)).clamp(0.0, 1.0);
              final double itemScale = math.max(0.0, (1.0 - shrink) * (1.0 - dismissal));
              final double contentAlpha = ((1.0 - collapse / GlassRadialMenuDefaults.contentFadeEnd).clamp(0.0, 1.0) *
                      (1.0 - dismissal / GlassRadialMenuDefaults.dismissContentFadeEnd).clamp(0.0, 1.0))
                  .clamp(0.0, 1.0);
              final double travel = (4.0 * e * collapse).clamp(0.0, 1.0);
              final double merge = widget.travelMergeRadius * travel * (1.0 - dismissal).clamp(0.0, 1.0);

              final double size = GlassRadialMenuDefaults.itemSize *
                  glassLerp(1.0, GlassRadialMenuDefaults.selectedScale, math.max(0.0, selectionRaw)) *
                  (1.0 - GlassRadialMenuDefaults.shoveSquish * squish).clamp(0.5, 1.2);
              final double corner = glassLerp(size / 2.0, PressShape.corner(size), sc);

              final Offset center = _anchor + (turned - _anchor) * e;
              final Color tint = Color.lerp(colors.containerColor, colors.selectedContainerColor, sc)!;
              final Color contentColor = Color.lerp(colors.contentColor, colors.selectedContentColor, sc)!;
              final GlassRadialMenuItem item = widget.items[i];

              children.add(
                Positioned(
                  left: center.dx - size / 2.0,
                  top: center.dy - size / 2.0,
                  width: size,
                  height: size,
                  child: Semantics(
                    button: true,
                    label: active && contentAlpha > 0.5 ? item.label : null,
                    child: GlassElement(
                      corners: GlassCorners.all(corner),
                      tint: tint.withTint(widget.tintAlpha),
                      group: _group,
                      scale: itemScale,
                      appearance: appearance,
                      mergeRadius: merge,
                      child: Opacity(
                        opacity: contentAlpha,
                        child: Center(
                          child: IconTheme(
                            data: IconThemeData(color: contentColor, size: GlassRadialMenuDefaults.iconSize),
                            child: SizedBox.square(
                              dimension: GlassRadialMenuDefaults.iconSize,
                              child: Center(child: item.icon),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            return Stack(clipBehavior: Clip.none, children: children);
          },
        ),
      ),
    );
  }
}

/// Paints the radial menu's scrim and lifted source. Place it in a
/// [GlassScope.underlay] and set [GlassRadialMenu.paintBackdrop] to false so
/// the scrim dims the backdrop while the glass draws bright above it.
class GlassRadialMenuBackdrop extends StatefulWidget {
  const GlassRadialMenuBackdrop({
    super.key,
    required this.controller,
    this.colors,
    this.liftedBuilder,
    this.blockTouches = true,
  });

  final GlassRadialMenuController controller;
  final GlassRadialMenuColors? colors;
  final Widget Function(BuildContext context, Object key)? liftedBuilder;

  /// Blocks pointer events to the content below while the menu is open.
  final bool blockTouches;

  @override
  State<GlassRadialMenuBackdrop> createState() => _GlassRadialMenuBackdropState();
}

class _GlassRadialMenuBackdropState extends State<GlassRadialMenuBackdrop> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant GlassRadialMenuBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final GlassRadialMenuColors colors = widget.colors ?? GlassRadialMenuDefaults.colors(scheme);
    final GlassRadialMenuController controller = widget.controller;
    final double progress = controller.progress;
    final double scrimAlpha = (colors.scrimColor.a * progress).clamp(0.0, 1.0);
    final Object? key = controller.sourceKey;
    final Rect? source = controller.sourceRect;
    final bool active = controller.isOpen || key != null || scrimAlpha > 0.001;

    Widget content = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (scrimAlpha > 0.001)
          ColoredBox(color: colors.scrimColor.withValues(alpha: scrimAlpha)),
        if (key != null && source != null && widget.liftedBuilder != null) _lifted(context, key, source, progress),
      ],
    );
    if (widget.blockTouches) {
      content = Listener(behavior: HitTestBehavior.opaque, child: content);
    }
    return IgnorePointer(ignoring: !active, child: content);
  }

  Widget _lifted(BuildContext context, Object key, Rect globalRect, double progress) {
    final RenderObject? object = context.findRenderObject();
    Offset origin = Offset.zero;
    if (object is RenderBox && object.attached) origin = object.localToGlobal(Offset.zero);
    final Rect local = globalRect.shift(-origin);
    final double lift = 1.0 + (GlassRadialMenuDefaults.liftScale - 1.0) * progress;
    return Positioned(
      left: local.left,
      top: local.top,
      width: local.width,
      height: local.height,
      child: IgnorePointer(
        child: Transform.scale(
          scale: lift,
          child: widget.liftedBuilder!(context, key),
        ),
      ),
    );
  }
}
