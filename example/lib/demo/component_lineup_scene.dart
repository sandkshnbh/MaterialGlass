import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:materialglass/materialglass.dart';

import 'theme.dart';
import 'widgets.dart';

const List<String> _groupLabels = <String>['Day', 'Week', 'Month'];
const double _controlsSpacing = 32.0;

/// From the status bar to the split button.
const double _topGap = 48.0;

/// From the bottom of the group to the nav bar.
const double _bottomGap = 64.0;

const List<GlassToolbarDestination> _toolbarDestinations = <GlassToolbarDestination>[
  GlassToolbarDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
  GlassToolbarDestination(icon: Icon(Icons.person_rounded), label: 'Profile'),
  GlassToolbarDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
  GlassToolbarDestination(icon: Icon(Icons.chat_bubble_rounded), label: 'Chat'),
];

/// The glass FAB menu, media controls and floating toolbar stacked near the
/// bottom of a themed dot grid, driven by one state so they animate together:
/// the play button, the toolbar's Home button and the menu's FAB all toggle
/// it. Side buttons out of the play button, FAB out of the pill, items out of
/// the FAB, for comparing all three side by side, with the split button and
/// button group up top.
class ComponentLineupScene extends StatefulWidget {
  const ComponentLineupScene({super.key});

  @override
  State<ComponentLineupScene> createState() => _ComponentLineupSceneState();
}

class _ComponentLineupSceneState extends State<ComponentLineupScene> {
  bool _out = false;
  int _selectedGroup = 0;
  int _selectedDestination = 0;

  @override
  Widget build(BuildContext context) {
    final ThemeSettings settings = ThemeSettingsScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double topInset = padding.top;
    final double bottomInset = padding.bottom;
    const GlassFabSize fabSize = GlassFabSize.baseline;
    final double controlsBottom = bottomInset + _bottomGap;
    final GlassAppearance barAppearance = GlassSplitButtonDefaults.appearance(GlassButtonSize.small)
        .copyWith(blurRadius: 1.0);

    return Material(
      color: scheme.surface,
      child: GlassScope(
        background: const DotGrid(),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double fabEndMargin = math.max(0.0, (constraints.maxWidth - fabSize.containerSize) / 2.0);
            return Stack(
              children: <Widget>[
                Positioned(
                  left: 16,
                  top: topInset + 8,
                  child: GlassIconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    size: GlassButtonSize.small,
                    width: GlassIconButtonWidth.wide,
                    appearance: barAppearance,
                    semanticLabel: 'Back',
                    child: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: topInset + _topGap,
                  child: Center(
                    child: GlassSplitButton(
                      onLeadingClick: () {},
                      checked: _out,
                      onCheckedChange: (bool value) => setState(() => _out = value),
                      colors: GlassSplitButtonDefaults.primaryColors(scheme),
                      icon: const Icon(Icons.send_rounded),
                      label: 'Send',
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: topInset + _topGap + GlassButtonSize.medium.height + _controlsSpacing,
                  child: Center(
                    child: GlassButtonGroup(
                      checked: List<bool>.generate(
                        _groupLabels.length,
                        (int index) => index == _selectedGroup,
                      ),
                      onCheckedChange: (int index, bool _) => setState(() => _selectedGroup = index),
                      itemBuilder: (BuildContext context, int index) => Text(_groupLabels[index]),
                    ),
                  ),
                ),
                Positioned(
                  right: fabEndMargin,
                  bottom: controlsBottom +
                      GlassFloatingToolbarDefaults.containerHeight +
                      _controlsSpacing +
                      GlassMediaControlsDefaults.height +
                      _controlsSpacing,
                  child: GlassFabMenu(
                    expanded: _out,
                    fabSize: fabSize,
                    onExpandedChange: (bool value) => setState(() => _out = value),
                    items: <GlassFabMenuItem>[
                      GlassFabMenuItem(
                        icon: const Icon(Icons.radio_rounded),
                        label: 'New station',
                        onTap: () {},
                      ),
                      GlassFabMenuItem(
                        icon: const Icon(Icons.palette_rounded),
                        label: 'Theme color',
                        onTap: settings.nextSeed,
                      ),
                      GlassFabMenuItem(
                        icon: const Icon(Icons.music_note_rounded),
                        label: 'New playlist',
                        onTap: () {},
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: controlsBottom,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: _controlsSpacing,
                    children: <Widget>[
                      GlassMediaControls(
                        playing: _out,
                        onPlayingChange: (bool value) => setState(() => _out = value),
                        onReplay: () {},
                        onForward: () {},
                      ),
                      GlassHorizontalFloatingToolbar(
                        destinations: _toolbarDestinations,
                        selectedIndex: _selectedDestination,
                        onSelected: (int index) {
                          setState(() {
                            _selectedDestination = index;
                            if (index == 0) _out = !_out;
                          });
                        },
                        showFab: _out,
                        onFabClick: () {},
                        selectedContainerColor: scheme.primary,
                        selectedContentColor: scheme.onPrimary,
                      ),
                    ],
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
