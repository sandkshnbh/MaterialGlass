import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:materialglass/materialglass.dart';

import 'theme.dart';
import 'widgets.dart';

/// Where the component sits in the space above the sheet.
enum StageAlignment { center, bottom, bottomEnd }

/// What the glass refracts.
enum Backdrop {
  dots('Dots'),
  stripes('Stripes'),
  photo('Photo'),
  gallery('Gallery');

  const Backdrop(this.label);

  final String label;
}

/// The glass settings every page shares: the appearance, and how strongly
/// the container color tints it.
class PlaygroundTweaks {
  const PlaygroundTweaks({required this.appearance, required this.tintAlpha});

  final GlassAppearance appearance;
  final double tintAlpha;
}

typedef PlaygroundControlsBuilder = Widget Function(BuildContext context, PlaygroundTweaks tweaks);
typedef PlaygroundStageBuilder = Widget Function(BuildContext context, PlaygroundTweaks tweaks);
typedef PlaygroundLayerBuilder = Widget Function(BuildContext context, PlaygroundTweaks tweaks);

const double _dragHandleHeight = 48.0;
const double _headerHeight = 64.0;
const double _stageMargin = 24.0;
const double _sheetMaxFraction = 0.55;

/// One component on its own, over a backdrop of your choice, with a tweaks
/// sheet: [controls] for the component's own parameters on top, then the
/// glass (shared by every page's sheet, reset per page), the color settings
/// (shared across pages, see [ThemeSettings]) and the backdrop.
///
/// The component ([stage]) stays in view as the sheet is dragged, placed by
/// [alignment] in whatever space is left above it. A [fullBleed] page draws
/// its own backdrop in [backgroundBuilder] / [underlayBuilder], filling the
/// screen, and gets no backdrop picker.
class ComponentPlayground extends StatefulWidget {
  const ComponentPlayground({
    super.key,
    required this.title,
    required this.hint,
    required this.defaultAppearance,
    this.defaultTintAlpha = 0.75,
    this.alignment = StageAlignment.center,
    this.fullBleed = false,
    required this.controls,
    required this.stage,
    this.backgroundBuilder,
    this.underlayBuilder,
    this.hideBackWith,
  });

  final String title;
  final String hint;

  /// The component's own glass, which the sliders start from and reset to.
  /// May change with the component's parameters; untouched, the sliders
  /// follow it.
  final GlassAppearance defaultAppearance;
  final double defaultTintAlpha;
  final StageAlignment alignment;
  final bool fullBleed;
  final PlaygroundControlsBuilder controls;
  final PlaygroundStageBuilder stage;

  /// Full-bleed pages provide their own background (the scope's captured
  /// backdrop) and optional underlay (scrim + lifted tile).
  final PlaygroundLayerBuilder? backgroundBuilder;
  final PlaygroundLayerBuilder? underlayBuilder;

  /// A radial menu that slides the back button out of the way while open.
  final GlassRadialMenuController? hideBackWith;

  @override
  State<ComponentPlayground> createState() => _ComponentPlaygroundState();
}

class _ComponentPlaygroundState extends State<ComponentPlayground> with SingleTickerProviderStateMixin {
  late final AnimationController _sheetAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  GlassAppearance? _appearanceOverride;
  double? _tintOverride;
  Backdrop _backdrop = Backdrop.dots;

  double _peek = 0.0;
  double _max = 0.0;

  @override
  void dispose() {
    _sheetAnim.dispose();
    super.dispose();
  }

  void _animateSheet(bool expand) {
    _sheetAnim.animateTo(
      expand ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _toggleSheet() => _animateSheet(_sheetAnim.value < 0.5);

  void _onSheetDragStart(DragStartDetails details) {
    _sheetAnim.stop();
  }

  void _onSheetDragUpdate(DragUpdateDetails details) {
    final double range = _max - _peek;
    if (range <= 1.0) return;
    final double dy = details.primaryDelta ?? details.delta.dy;
    _sheetAnim.value = (_sheetAnim.value - dy / range).clamp(0.0, 1.0);
  }

  void _onSheetDragEnd(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0.0;
    final bool expand;
    if (velocity < -300.0) {
      expand = true;
    } else if (velocity > 300.0) {
      expand = false;
    } else {
      expand = _sheetAnim.value > 0.5;
    }
    _animateSheet(expand);
  }

  double _sheetHeightFor(double screenHeight, double bottomInset) {
    final double peek = _dragHandleHeight + _headerHeight + bottomInset;
    final double max = math.max(peek, screenHeight * _sheetMaxFraction);
    return lerpDouble(peek, max, _sheetAnim.value)!;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double topInset = padding.top;
    final double bottomInset = padding.bottom;
    final PlaygroundTweaks tweaks = PlaygroundTweaks(
      appearance: _appearanceOverride ?? widget.defaultAppearance,
      tintAlpha: _tintOverride ?? widget.defaultTintAlpha,
    );

    return Scaffold(
      backgroundColor: scheme.surface,
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double screenHeight = constraints.maxHeight;
          _peek = _dragHandleHeight + _headerHeight + bottomInset;
          _max = math.max(_peek, screenHeight * _sheetMaxFraction);
          return Stack(
            children: <Widget>[
              Positioned.fill(
                child: _buildScope(context, tweaks, screenHeight, topInset, bottomInset),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedBuilder(
                  animation: _sheetAnim,
                  builder: (BuildContext context, Widget? _) {
                    final double sheetHeight = _sheetHeightFor(screenHeight, bottomInset);
                    return _buildSheet(context, tweaks, sheetHeight, bottomInset);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildScope(
    BuildContext context,
    PlaygroundTweaks tweaks,
    double screenHeight,
    double topInset,
    double bottomInset,
  ) {
    final Widget background;
    if (widget.fullBleed) {
      background = widget.backgroundBuilder?.call(context, tweaks) ?? const SizedBox.expand();
    } else {
      background = _backdropContent(context, topInset, bottomInset);
    }
    final Widget? underlay = widget.fullBleed ? widget.underlayBuilder?.call(context, tweaks) : null;
    final Alignment alignment = switch (widget.alignment) {
      StageAlignment.center => Alignment.center,
      StageAlignment.bottom => Alignment.bottomCenter,
      StageAlignment.bottomEnd => Alignment.bottomRight,
    };

    return GlassScope(
      background: background,
      underlay: underlay,
      child: Stack(
        children: <Widget>[
          if (widget.fullBleed)
            Positioned.fill(child: widget.stage(context, tweaks))
          else
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _sheetAnim,
                builder: (BuildContext context, Widget? _) {
                  final double sheetHeight = _sheetHeightFor(screenHeight, bottomInset);
                  final double available = math.max(
                    0.0,
                    screenHeight - topInset - _stageMargin - sheetHeight - _stageMargin,
                  );
                  return Padding(
                    padding: EdgeInsets.only(top: topInset + _stageMargin),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        height: available,
                        width: double.infinity,
                        child: Align(
                          alignment: alignment,
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: widget.alignment == StageAlignment.bottomEnd ? _stageMargin : 0.0,
                            ),
                            child: widget.stage(context, tweaks),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          Positioned(
            left: 16,
            top: topInset + 8,
            child: _buildBackButton(context),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    final Widget button = GlassIconButton(
      onPressed: () => Navigator.of(context).maybePop(),
      size: GlassButtonSize.small,
      width: GlassIconButtonWidth.wide,
      appearance: GlassSplitButtonDefaults.appearance(GlassButtonSize.small).copyWith(blurRadius: 1.0),
      semanticLabel: 'Back',
      child: const Icon(Icons.arrow_back_rounded),
    );
    final GlassRadialMenuController? menu = widget.hideBackWith;
    if (menu == null) return button;
    return AnimatedBuilder(
      animation: menu,
      builder: (BuildContext context, Widget? child) {
        final double p = math.max(0.0, menu.progress);
        return IgnorePointer(
          ignoring: p > 0.3,
          child: Opacity(
            opacity: (1.0 - p).clamp(0.0, 1.0),
            child: Transform.translate(offset: Offset(-p * 120.0, 0.0), child: child),
          ),
        );
      },
      child: button,
    );
  }

  Widget _backdropContent(BuildContext context, double topInset, double bottomInset) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double peek = _dragHandleHeight + _headerHeight + bottomInset;
    switch (_backdrop) {
      case Backdrop.dots:
        return const DotGrid();
      case Backdrop.stripes:
        return const StripesBackground();
      case Backdrop.photo:
        return ColoredBox(
          color: scheme.surface,
          child: const AssetPhoto(kAlbumLanterns),
        );
      case Backdrop.gallery:
        return ColoredBox(
          color: scheme.surface,
          child: GridView.builder(
            padding: EdgeInsets.fromLTRB(2, topInset + 2, 2, peek),
            physics: const AlwaysScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
            ),
            itemCount: kAlbumArt.length * 3,
            itemBuilder: (BuildContext context, int index) {
              return ColoredBox(
                color: scheme.surfaceContainerHigh,
                child: AssetPhoto(kAlbumArt[index % kAlbumArt.length]),
              );
            },
          ),
        );
    }
  }

  Widget _buildSheet(
    BuildContext context,
    PlaygroundTweaks tweaks,
    double sheetHeight,
    double bottomInset,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final ThemeSettings settings = ThemeSettingsScope.of(context);
    final bool glassChanged = _appearanceOverride != null || _tintOverride != null;

    return SizedBox(
      height: sheetHeight,
      child: Material(
        color: scheme.surfaceContainerLow,
        elevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.35),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: <Widget>[
            Semantics(
              button: true,
              label: _sheetAnim.value > 0.5 ? 'Collapse controls' : 'Expand controls',
              onTap: _toggleSheet,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggleSheet,
                onVerticalDragStart: _onSheetDragStart,
                onVerticalDragUpdate: _onSheetDragUpdate,
                onVerticalDragEnd: _onSheetDragEnd,
                child: SizedBox(
                  height: _dragHandleHeight,
                  width: double.infinity,
                  child: Center(
                    child: Container(
                      width: 32,
                      height: 4,
                      decoration: BoxDecoration(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: _headerHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.title,
                        style: text.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + bottomInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 28,
                  children: <Widget>[
                    _Section(
                      title: 'Component',
                      child: widget.controls(context, tweaks),
                    ),
                    _Section(
                      title: 'Glass',
                      action: TextButton(
                        onPressed: glassChanged
                            ? () => setState(() {
                                _appearanceOverride = null;
                                _tintOverride = null;
                              })
                            : null,
                        child: const Text('Reset'),
                      ),
                      child: _GlassControls(
                        tweaks: tweaks,
                        onAppearanceChange: (GlassAppearance value) =>
                            setState(() => _appearanceOverride = value),
                        onTintChange: (double value) => setState(() => _tintOverride = value),
                      ),
                    ),
                    _Section(
                      title: 'Color',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: <Widget>[
                          SwitchControl(
                            label: 'Dark theme',
                            value: settings.dark,
                            onChanged: settings.setDark,
                          ),
                          SeedSelector(seed: settings.seed, onSeedChange: settings.setSeed),
                          ChipsControl<GlassPaletteStyle>(
                            label: 'Palette style',
                            options: GlassPaletteStyle.values,
                            selected: settings.style,
                            labelBuilder: (GlassPaletteStyle style) => style.label,
                            onSelect: settings.setStyle,
                          ),
                          Text(
                            settings.style.description,
                            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                          const RoleSwatches(),
                        ],
                      ),
                    ),
                    if (!widget.fullBleed)
                      _Section(
                        title: 'Backdrop',
                        child: ChipsControl<Backdrop>(
                          options: Backdrop.values,
                          selected: _backdrop,
                          labelBuilder: (Backdrop backdrop) => backdrop.label,
                          onSelect: (Backdrop backdrop) => setState(() => _backdrop = backdrop),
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

class _Section extends StatelessWidget {
  const _Section({required this.title, this.action, required this.child});

  final String title;
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.primary),
                ),
              ),
              ?action,
            ],
          ),
        ),
        child,
      ],
    );
  }
}

class _GlassControls extends StatelessWidget {
  const _GlassControls({
    required this.tweaks,
    required this.onAppearanceChange,
    required this.onTintChange,
  });

  final PlaygroundTweaks tweaks;
  final ValueChanged<GlassAppearance> onAppearanceChange;
  final ValueChanged<double> onTintChange;

  @override
  Widget build(BuildContext context) {
    final GlassAppearance appearance = tweaks.appearance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FloatControl(
          label: 'Tint',
          value: tweaks.tintAlpha,
          min: 0.0,
          max: 1.0,
          format: (double value) => '${(value * 100).round()}%',
          onChanged: onTintChange,
        ),
        DpControl(
          label: 'Bevel width',
          value: appearance.bevelWidth,
          min: 0.0,
          max: 40.0,
          onChanged: (double value) => onAppearanceChange(appearance.copyWith(bevelWidth: value)),
        ),
        DpControl(
          label: 'Extrusion',
          value: appearance.extrusion,
          min: 0.0,
          max: 16.0,
          decimals: 1,
          onChanged: (double value) => onAppearanceChange(appearance.copyWith(extrusion: value)),
        ),
        FloatControl(
          label: 'Refraction',
          value: appearance.strength,
          min: 0.0,
          max: 200.0,
          format: (double value) => '${value.round()}',
          onChanged: (double value) => onAppearanceChange(appearance.copyWith(strength: value)),
        ),
        FloatControl(
          label: 'Chromatic aberration',
          value: appearance.aberration,
          min: 0.0,
          max: 64.0,
          format: (double value) => '${value.round()}px',
          onChanged: (double value) => onAppearanceChange(appearance.copyWith(aberration: value)),
        ),
        DpControl(
          label: 'Blur',
          value: appearance.blurRadius,
          min: 0.0,
          max: 8.0,
          decimals: 1,
          onChanged: (double value) => onAppearanceChange(appearance.copyWith(blurRadius: value)),
        ),
      ],
    );
  }
}
