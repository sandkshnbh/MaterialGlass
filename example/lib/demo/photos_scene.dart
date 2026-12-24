import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:materialglass/materialglass.dart';

import 'theme.dart';
import 'widgets.dart';

const double _barMargin = 16.0;
const double _barTopGap = 8.0;
const double _barHeight = 40.0;
const double _cellSpacing = 2.0;
const double _minCellSize = 128.0;
const double _selectedInset = 10.0;
const double _selectedCorner = 16.0;
const double _checkBadgeSize = 24.0;
const GlassButtonSize _barSize = GlassButtonSize.small;
const EdgeInsets _filterPadding = EdgeInsets.symmetric(horizontal: 14.0);
const EdgeInsets _monthPadding = EdgeInsets.symmetric(horizontal: 16.0);

class _MonthInfo {
  const _MonthInfo(this.name, this.count);

  final String name;
  final int count;
}

const List<_MonthInfo> _months = <_MonthInfo>[
  _MonthInfo('December', 9),
  _MonthInfo('November', 12),
  _MonthInfo('October', 9),
];

class _PaletteChoice {
  const _PaletteChoice(this.style, this.icon, this.label);

  final GlassPaletteStyle style;
  final IconData icon;
  final String label;
}

/// The FAB menu's palette styles, nearest the FAB first: three that look far
/// apart.
const List<_PaletteChoice> _paletteChoices = <_PaletteChoice>[
  _PaletteChoice(GlassPaletteStyle.tonalSpot, Icons.palette_rounded, 'Tonal spot'),
  _PaletteChoice(GlassPaletteStyle.expressive, Icons.auto_awesome_rounded, 'Expressive'),
  _PaletteChoice(GlassPaletteStyle.monochrome, Icons.contrast_rounded, 'Monochrome'),
];

List<String> _monthPhotos(int month) {
  return List<String>.generate(
    _months[month].count,
    (int j) => kAlbumArt[(j * 7 + month * 5) % kAlbumArt.length],
  );
}

/// A rebuild of the iOS Google Photos top bar: a filter button and a month
/// pill as one glass split button, centered, with an overflow button at the
/// end. The month pill follows the scroll and selects every photo in that
/// month; a "× count" pill comes in at the start. The FAB menu swaps palette
/// styles.
class PhotosScene extends StatefulWidget {
  const PhotosScene({super.key});

  @override
  State<PhotosScene> createState() => _PhotosSceneState();
}

class _PhotosSceneState extends State<PhotosScene> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _gridKey = GlobalKey();
  final List<GlobalKey> _monthKeys = <GlobalKey>[GlobalKey(), GlobalKey(), GlobalKey()];

  int? _selectedMonth;
  bool _menuExpanded = false;
  int _month = 0;
  bool _monthCheckScheduled = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_scheduleMonthCheck);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateMonth());
  }

  @override
  void dispose() {
    _scroll.removeListener(_scheduleMonthCheck);
    _scroll.dispose();
    super.dispose();
  }

  void _scheduleMonthCheck() {
    if (_monthCheckScheduled) return;
    _monthCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _monthCheckScheduled = false;
      _updateMonth();
    });
  }

  void _updateMonth() {
    if (!mounted) return;
    final RenderObject? gridObject = _gridKey.currentContext?.findRenderObject();
    if (gridObject is! RenderBox || !gridObject.attached || !gridObject.hasSize) return;
    final double viewportTop = gridObject.localToGlobal(Offset.zero).dy;
    int month = 0;
    for (int m = 0; m < _monthKeys.length; m++) {
      final RenderObject? object = _monthKeys[m].currentContext?.findRenderObject();
      if (object is RenderBox && object.attached && object.hasSize) {
        final double top = object.localToGlobal(Offset.zero).dy - viewportTop;
        if (top <= 1.0) month = m;
      }
    }
    if (month != _month) setState(() => _month = month);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeSettings settings = ThemeSettingsScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double topInset = padding.top;
    final double bottomInset = padding.bottom;

    final List<GlassFabMenuItem> paletteItems = <GlassFabMenuItem>[
      for (final _PaletteChoice choice in _paletteChoices)
        GlassFabMenuItem(
          icon: Icon(
            choice.style == settings.style ? Icons.check_rounded : choice.icon,
          ),
          label: choice.label,
          onTap: () => settings.setStyle(choice.style),
        ),
    ];

    return Material(
      color: scheme.surface,
      child: GlassScope(
        background: _PhotosGrid(
        key: _gridKey,
        controller: _scroll,
        monthKeys: _monthKeys,
        selectedMonth: _selectedMonth,
        bottomInset: bottomInset,
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: _barMargin,
            bottom: bottomInset + _barMargin,
            child: GlassFabMenu(
              expanded: _menuExpanded,
              onExpandedChange: (bool value) => setState(() => _menuExpanded = value),
              items: paletteItems,
            ),
          ),
          Positioned(
            left: _barMargin,
            top: topInset + _barTopGap,
            child: GlassIconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              size: _barSize,
              width: GlassIconButtonWidth.wide,
              semanticLabel: 'Back',
              child: const Icon(Icons.arrow_back_rounded),
            ),
          ),
          Positioned(
            left: _barMargin,
            top: topInset + _barTopGap + _barHeight + 8,
            child: _ClearSelectionPill(
              count: _selectedMonth == null ? null : _months[_selectedMonth!].count,
              onClear: () => setState(() => _selectedMonth = null),
            ),
          ),
          Positioned(
            left: _barMargin,
            right: _barMargin,
            top: topInset + _barTopGap,
            child: SizedBox(
              height: _barHeight,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: <Widget>[
                  GlassSplitButton(
                    onLeadingClick: settings.nextSeed,
                    checked: _selectedMonth == _month,
                    onCheckedChange: (bool checked) {
                      setState(() => _selectedMonth = checked ? _month : null);
                    },
                    size: _barSize,
                    colors: GlassSplitButtonDefaults.primaryColors(scheme),
                    leadingPadding: _filterPadding,
                    trailingPadding: _monthPadding,
                    trailingBuilder: (BuildContext context, double progress, Color color) {
                      return _MonthLabel(month: _month);
                    },
                    trailingSemanticLabel: 'Select month, ${_months[_month].name}',
                    trailingStateLabel: (bool checked) =>
                        checked ? 'Month selected' : 'Month not selected',
                    semanticLabel: 'Change theme color',
                    icon: const Icon(Icons.filter_list_rounded),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GlassIconButton(
                      onPressed: () => settings.setDark(!settings.dark),
                      size: _barSize,
                      width: GlassIconButtonWidth.wide,
                      semanticLabel: settings.dark ? 'Light mode' : 'Dark mode',
                      child: const Icon(Icons.more_horiz_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _PhotosGrid extends StatelessWidget {
  const _PhotosGrid({
    super.key,
    required this.controller,
    required this.monthKeys,
    required this.selectedMonth,
    required this.bottomInset,
  });

  final ScrollController controller;
  final List<GlobalKey> monthKeys;
  final int? selectedMonth;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surface,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final int columns = math.max(1, (constraints.maxWidth / _minCellSize).floor());
          final SliverGridDelegate gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: _cellSpacing,
            crossAxisSpacing: _cellSpacing,
          );
          final List<Widget> slivers = <Widget>[];
          for (int m = 0; m < _months.length; m++) {
            if (m > 0) {
              slivers.add(
                SliverToBoxAdapter(
                  child: Padding(
                    key: monthKeys[m],
                    padding: const EdgeInsetsDirectional.fromSTEB(_barMargin, 24, _barMargin, 12),
                    child: Text(
                      _months[m].name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.onSurface),
                    ),
                  ),
                ),
              );
            }
            final List<String> assets = _monthPhotos(m);
            slivers.add(
              SliverGrid(
                gridDelegate: gridDelegate,
                delegate: SliverChildBuilderDelegate(
                  (BuildContext context, int index) {
                    final Widget cell = _PhotoCell(
                      asset: assets[index],
                      selected: selectedMonth == m,
                    );
                    if (m == 0 && index == 0) {
                      return KeyedSubtree(key: monthKeys[0], child: cell);
                    }
                    return cell;
                  },
                  childCount: assets.length,
                ),
              ),
            );
          }
          return CustomScrollView(
            key: const PageStorageKey<String>('photos-grid'),
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              ...slivers,
              SliverToBoxAdapter(child: SizedBox(height: bottomInset)),
            ],
          );
        },
      ),
    );
  }
}

/// The month you have scrolled to, rolling up to an older month and down to a
/// newer one. Its size animates, and the glass follows it.
class _MonthLabel extends StatefulWidget {
  const _MonthLabel({required this.month});

  final int month;

  @override
  State<_MonthLabel> createState() => _MonthLabelState();
}

class _MonthLabelState extends State<_MonthLabel> {
  int? _previousMonth;

  @override
  void didUpdateWidget(covariant _MonthLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.month != widget.month) {
      _previousMonth = oldWidget.month;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool older = _previousMonth != null && widget.month > _previousMonth!;
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      alignment: Alignment.center,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: <Widget>[
              ...previousChildren,
              ?currentChild,
            ],
          );
        },
        transitionBuilder: (Widget child, Animation<double> animation) {
          final bool incoming = child.key == ValueKey<int>(widget.month);
          final double sign = incoming ? (older ? 1.0 : -1.0) : (older ? -1.0 : 1.0);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(begin: Offset(0, sign), end: Offset.zero).animate(animation),
              child: child,
            ),
          );
        },
        child: Text(
          _months[widget.month].name,
          key: ValueKey<int>(widget.month),
          maxLines: 1,
          softWrap: false,
        ),
      ),
    );
  }
}

/// A square photo that, selected, shrinks into its cell, rounds off and gets
/// a check badge.
class _PhotoCell extends StatefulWidget {
  const _PhotoCell({required this.asset, required this.selected});

  final String asset;
  final bool selected;

  @override
  State<_PhotoCell> createState() => _PhotoCellState();
}

class _PhotoCellState extends State<_PhotoCell> with SingleTickerProviderStateMixin {
  late final SpringValue _selected = SpringValue(this, initial: widget.selected ? 1.0 : 0.0);

  @override
  void didUpdateWidget(covariant _PhotoCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      _selected.animateTo(
        widget.selected ? 1.0 : 0.0,
        stiffness: 400.0,
        dampingRatio: 0.8,
      );
    }
  }

  @override
  void dispose() {
    _selected.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _selected,
      builder: (BuildContext context, Widget? _) {
        final double t = _selected.value;
        final double tc = t.clamp(0.0, 1.0);
        return AspectRatio(
          aspectRatio: 1.0,
          child: ColoredBox(
            color: scheme.surfaceContainer,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.all(_selectedInset * tc),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(_selectedCorner * tc),
                    child: AssetPhoto(widget.asset),
                  ),
                ),
                if (t > 0.001)
                  Positioned(
                    left: 4,
                    top: 4,
                    child: Opacity(
                      opacity: tc,
                      child: Transform.scale(
                        scale: t.clamp(0.0, 1.4),
                        child: Container(
                          width: _checkBadgeSize,
                          height: _checkBadgeSize,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: scheme.surface, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Icon(Icons.check_rounded, size: 16, color: scheme.onPrimary),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Photos' "× count" pill, in while there is a selection. It grows out of
/// nothing and shrinks back away, keeping its last count while it leaves.
class _ClearSelectionPill extends StatefulWidget {
  const _ClearSelectionPill({required this.count, required this.onClear});

  final int? count;
  final VoidCallback onClear;

  @override
  State<_ClearSelectionPill> createState() => _ClearSelectionPillState();
}

class _ClearSelectionPillState extends State<_ClearSelectionPill> with TickerProviderStateMixin {
  late final SpringValue _scale = SpringValue(this, initial: widget.count != null ? 1.0 : 0.0);
  late final PressSprings _press = PressSprings(
    this,
    pressStiffness: 300.0,
    pressDampingRatio: 0.85,
    shoveStiffness: GlassSplitButtonDefaults.shoveStiffness,
    shoveDampingRatio: GlassSplitButtonDefaults.shoveDamping,
    squishStiffness: 800.0,
    squishDampingRatio: 0.85,
  );
  late final Listenable _animation = Listenable.merge(<Listenable>[_scale, _press]);
  int _lastCount = 0;

  @override
  void initState() {
    super.initState();
    _lastCount = widget.count ?? 0;
  }

  @override
  void didUpdateWidget(covariant _ClearSelectionPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool wasVisible = oldWidget.count != null;
    final bool visible = widget.count != null;
    if (visible) _lastCount = widget.count!;
    if (wasVisible != visible) {
      _scale.animateTo(visible ? 1.0 : 0.0, stiffness: 400.0, dampingRatio: 0.8);
    }
  }

  @override
  void dispose() {
    _scale.dispose();
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool visible = widget.count != null;
    return AnimatedBuilder(
      animation: _animation,
      builder: (BuildContext context, Widget? _) {
        final double s = _scale.value.clamp(0.0, 1.4);
        final double press = math.max(0.0, _press.press.value);
        final double pressScale = PressShape.scale(press);
        final double glassScale = math.max(0.0, pressScale * s);
        final double squish = _press.squish.value.clamp(0.0, 1.2);
        final double corner = _barHeight / 2.0 + (PressShape.corner(_barHeight) - _barHeight / 2.0) * squish;
        final double cornerForGlass = glassScale > 0.02 ? corner / glassScale : corner;
        return IgnorePointer(
          ignoring: !visible || s < 0.05,
          child: Opacity(
            opacity: s.clamp(0.0, 1.0),
            child: GlassPressable(
              onTap: visible ? widget.onClear : null,
              enabled: visible,
              onPressedChanged: _press.setPressed,
              semanticLabel: 'Clear selection',
              semanticValue: '$_lastCount',
              excludeChildSemantics: true,
              child: GlassElement(
                corners: GlassCorners.all(cornerForGlass),
                tint: scheme.primaryContainer.withTint(GlassSplitButtonDefaults.tintAlpha),
                scale: glassScale,
                appearance: GlassSplitButtonDefaults.appearance(_barSize),
                child: SizedBox(
                  height: _barHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.close_rounded, size: 20, color: scheme.onPrimaryContainer),
                        const SizedBox(width: 8),
                        Text(
                          '$_lastCount',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ],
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
