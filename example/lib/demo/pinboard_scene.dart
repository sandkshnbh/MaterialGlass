import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:materialglass/materialglass.dart';

import 'theme.dart';
import 'widgets.dart';

/// Gap between tiles, and at the grid's sides.
const double _tileGap = 4.0;
const double _tileCorner = 12.0;

/// The toolbar's gap above the bottom of the screen.
const double _toolbarBottomGap = 16.0;

/// A Pinterest-style feed: a grid of rounded photo tiles with the glass
/// floating toolbar at the bottom. Long-pressing a pin lifts it over a scrim
/// and opens a glass radial menu under the finger, while the toolbar slides
/// out of the way. The + toggles dark mode.
class PinboardScene extends StatefulWidget {
  const PinboardScene({super.key});

  @override
  State<PinboardScene> createState() => _PinboardSceneState();
}

class _PinboardSceneState extends State<PinboardScene> {
  final GlassRadialMenuController _menu = GlassRadialMenuController();
  int _selected = 0;

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeSettings settings = ThemeSettingsScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double topInset = padding.top;
    final double bottomInset = padding.bottom;
    final double toolbarExit = bottomInset + _toolbarBottomGap + GlassFloatingToolbarDefaults.containerHeight + 16.0;

    final List<GlassRadialMenuItem> actions = <GlassRadialMenuItem>[
      GlassRadialMenuItem(icon: const Icon(Icons.bookmark_outline_rounded), label: 'Save'),
      GlassRadialMenuItem(icon: const Icon(Icons.share_rounded), label: 'Share'),
      GlassRadialMenuItem(icon: const Icon(Icons.image_search_rounded), label: 'Visual search'),
      GlassRadialMenuItem(icon: const Icon(Icons.send_rounded), label: 'Send'),
    ];

    final List<GlassToolbarDestination> destinations = const <GlassToolbarDestination>[
      GlassToolbarDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
      GlassToolbarDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
      GlassToolbarDestination(icon: Icon(Icons.chat_bubble_rounded), label: 'Messages'),
      GlassToolbarDestination(icon: Icon(Icons.notifications_rounded), label: 'Notifications'),
    ];

    return Material(
      color: scheme.surface,
      child: GlassScope(
        background: _PinboardFeed(menu: _menu, topInset: topInset, bottomInset: bottomInset),
      underlay: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: settings.dark ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        builder: (BuildContext context, double darkness, Widget? _) {
          final Color container = Color.lerp(scheme.primaryContainer, scheme.surfaceContainerHigh, darkness)!;
          final Color content = Color.lerp(scheme.onPrimaryContainer, scheme.onSurface, darkness)!;
          final GlassRadialMenuColors colors = GlassRadialMenuDefaults.colors(
            scheme,
            containerColor: container,
            contentColor: content,
            anchorColor: container,
          );
          return GlassRadialMenuBackdrop(
            controller: _menu,
            colors: colors,
            liftedBuilder: (BuildContext context, Object key) {
              final int index = key as int;
              return PhotoTile(asset: kFeedArt[index], tintIndex: index);
            },
          );
        },
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: settings.dark ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        builder: (BuildContext context, double darkness, Widget? _) {
          final Color container = Color.lerp(scheme.primaryContainer, scheme.surfaceContainerHigh, darkness)!;
          final Color content = Color.lerp(scheme.onPrimaryContainer, scheme.onSurface, darkness)!;
          final GlassRadialMenuColors radialColors = GlassRadialMenuDefaults.colors(
            scheme,
            containerColor: container,
            contentColor: content,
            anchorColor: container,
          );
          final GlassFloatingToolbarColors toolbarColors = GlassFloatingToolbarDefaults.colors(
            scheme,
            toolbarContainerColor: container,
            toolbarContentColor: content,
            fabContainerColor: scheme.tertiary,
            fabContentColor: scheme.onTertiary,
          );
          final GlassAppearance smallAppearance = GlassSplitButtonDefaults.appearance(GlassButtonSize.small)
              .copyWith(blurRadius: 1.0);
          return Stack(
            children: <Widget>[
              Positioned(
                left: 0,
                right: 0,
                bottom: bottomInset + _toolbarBottomGap,
                child: Center(
                  child: AnimatedBuilder(
                    animation: _menu,
                    builder: (BuildContext context, Widget? child) {
                      final double p = math.max(0.0, _menu.progress);
                      return IgnorePointer(
                        ignoring: p > 0.3,
                        child: Transform.translate(offset: Offset(0, p * toolbarExit), child: child),
                      );
                    },
                    child: GlassHorizontalFloatingToolbar(
                      destinations: destinations,
                      selectedIndex: _selected,
                      onSelected: (int index) => setState(() => _selected = index),
                      showFab: _selected == 0,
                      onFabClick: () => settings.setDark(!settings.dark),
                      colors: toolbarColors,
                      fabIcon: const Icon(Icons.add_rounded),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: topInset + 8,
                left: 16,
                child: AnimatedBuilder(
                  animation: _menu,
                  builder: (BuildContext context, Widget? child) {
                    final double p = math.max(0.0, _menu.progress);
                    return IgnorePointer(
                      ignoring: p > 0.3,
                      child: Transform.translate(offset: Offset(-p * 120.0, 0), child: child),
                    );
                  },
                  child: GlassIconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    size: GlassButtonSize.small,
                    width: GlassIconButtonWidth.wide,
                    appearance: smallAppearance,
                    semanticLabel: 'Back',
                    child: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
              ),
              Positioned.fill(
                child: GlassRadialMenu(
                  controller: _menu,
                  items: actions,
                  colors: radialColors,
                  paintBackdrop: false,
                ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }
}

class _PinboardFeed extends StatelessWidget {
  const _PinboardFeed({required this.menu, required this.topInset, required this.bottomInset});

  final GlassRadialMenuController menu;
  final double topInset;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surface,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final int columns = constraints.maxWidth < 600 ? 2 : 3;
          // Scrolled all the way down, the last row ends at the toolbar's
          // center line, so there is always something under the glass.
          final double bottom = bottomInset + _toolbarBottomGap + GlassFloatingToolbarDefaults.containerHeight / 2.0;
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(_tileGap, topInset + _tileGap, _tileGap, bottom),
            physics: const AlwaysScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: _tileGap,
              crossAxisSpacing: _tileGap,
              childAspectRatio: 0.8,
            ),
            itemCount: kFeedArt.length,
            itemBuilder: (BuildContext context, int index) {
              return GlassRadialMenuSource(
                controller: menu,
                sourceKey: index,
                child: AnimatedBuilder(
                  animation: menu,
                  builder: (BuildContext context, Widget? child) {
                    // The source tile hides while the menu draws its lifted copy.
                    return Opacity(opacity: menu.sourceKey == index ? 0.0 : 1.0, child: child);
                  },
                  child: PhotoTile(
                    asset: kFeedArt[index],
                    tintIndex: index,
                    corner: _tileCorner,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
