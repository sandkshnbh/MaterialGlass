import 'package:flutter/material.dart';
import 'package:materialglass/materialglass.dart';

import 'playground_shell.dart';
import 'theme.dart';
import 'widgets.dart';

Widget _controlColumn(List<Widget> children) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: children,
  );
}

// ---------------------------------------------------------------------------
// Split button
// ---------------------------------------------------------------------------

enum _SplitContent {
  label('Icon + label'),
  icon('Icon');

  const _SplitContent(this.title);

  final String title;
}

enum _SplitStyle {
  primary('Primary'),
  tonal('Tonal'),
  filled('Filled'),
  elevated('Elevated'),
  outlined('Outlined');

  const _SplitStyle(this.label);

  final String label;
}

/// M3's button color styles, from [GlassSplitButtonDefaults].
GlassSplitButtonColors _splitStyleColors(_SplitStyle style, ColorScheme scheme) {
  return switch (style) {
    _SplitStyle.primary => GlassSplitButtonDefaults.primaryColors(scheme),
    _SplitStyle.tonal => GlassSplitButtonDefaults.tonalColors(scheme),
    _SplitStyle.filled => GlassSplitButtonDefaults.filledColors(scheme),
    _SplitStyle.elevated => GlassSplitButtonDefaults.elevatedColors(scheme),
    _SplitStyle.outlined => GlassSplitButtonDefaults.outlinedColors(scheme),
  };
}

class SplitButtonPlaygroundPage extends StatefulWidget {
  const SplitButtonPlaygroundPage({super.key});

  @override
  State<SplitButtonPlaygroundPage> createState() => _SplitButtonPlaygroundPageState();
}

class _SplitButtonPlaygroundPageState extends State<SplitButtonPlaygroundPage> {
  _SplitContent _content = _SplitContent.label;
  GlassButtonSize _size = GlassButtonSize.medium;
  _SplitStyle _style = _SplitStyle.primary;
  double _gap = GlassSplitButtonDefaults.gap;
  Speed _checkedSpeed = Speed.mediumLow;
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ComponentPlayground(
      title: 'Split button',
      hint: 'Press either side; the trailing side toggles.',
      defaultAppearance: GlassSplitButtonDefaults.appearance(_size),
      defaultTintAlpha: GlassSplitButtonDefaults.tintAlpha,
      controls: (BuildContext context, PlaygroundTweaks tweaks) {
        return _controlColumn(<Widget>[
          ChipsControl<_SplitContent>(
            label: 'Content',
            options: _SplitContent.values,
            selected: _content,
            labelBuilder: (_SplitContent value) => value.title,
            onSelect: (_SplitContent value) => setState(() => _content = value),
          ),
          ChipsControl<GlassButtonSize>(
            label: 'Size',
            options: GlassButtonSize.values,
            selected: _size,
            labelBuilder: glassButtonSizeLabel,
            onSelect: (GlassButtonSize value) => setState(() => _size = value),
          ),
          ChipsControl<_SplitStyle>(
            label: 'Style',
            options: _SplitStyle.values,
            selected: _style,
            labelBuilder: (_SplitStyle value) => value.label,
            onSelect: (_SplitStyle value) => setState(() => _style = value),
          ),
          DpControl(
            label: 'Gap',
            value: _gap,
            min: 0.0,
            max: 16.0,
            onChanged: (double value) => setState(() => _gap = value),
          ),
          SpeedControl(
            label: 'Checked spring',
            value: _checkedSpeed,
            onChanged: (Speed value) => setState(() => _checkedSpeed = value),
          ),
        ]);
      },
      stage: (BuildContext context, PlaygroundTweaks tweaks) {
        return GlassSplitButton(
          onLeadingClick: () {},
          checked: _checked,
          onCheckedChange: (bool value) => setState(() => _checked = value),
          size: _size,
          colors: _splitStyleColors(_style, scheme),
          border: _style == _SplitStyle.outlined ? GlassSplitButtonDefaults.outlinedBorder(scheme) : null,
          appearance: tweaks.appearance,
          gap: _gap,
          tintAlpha: tweaks.tintAlpha,
          checkedStiffness: _checkedSpeed.stiffness,
          semanticLabel: _content == _SplitContent.icon ? 'Send' : null,
          icon: Icon(Icons.send_rounded, size: _size.leadingIconSize),
          label: _content == _SplitContent.label ? 'Send' : null,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Button group
// ---------------------------------------------------------------------------

enum _Selection {
  single('Single select'),
  multi('Multi select');

  const _Selection(this.label);

  final String label;
}

const List<String> _groupLabels = <String>['Day', 'Week', 'Month', 'Year', 'All'];

class ButtonGroupPlaygroundPage extends StatefulWidget {
  const ButtonGroupPlaygroundPage({super.key});

  @override
  State<ButtonGroupPlaygroundPage> createState() => _ButtonGroupPlaygroundPageState();
}

class _ButtonGroupPlaygroundPageState extends State<ButtonGroupPlaygroundPage> {
  GlassButtonSize _size = GlassButtonSize.medium;
  int _count = 3;
  _Selection _selection = _Selection.single;
  ColorRole _role = ColorRole.primary;
  double _gap = GlassButtonGroupDefaults.gap;
  Speed _checkedSpeed = Speed.mediumLow;
  Set<int> _checked = <int>{0};

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final RoleColors colors = roleColors(scheme, _role);
    return ComponentPlayground(
      title: 'Button group',
      hint: 'Tap to select; press to squeeze the neighbors.',
      defaultAppearance: GlassButtonGroupDefaults.appearance(_size),
      defaultTintAlpha: GlassButtonGroupDefaults.tintAlpha,
      controls: (BuildContext context, PlaygroundTweaks tweaks) {
        return _controlColumn(<Widget>[
          ChipsControl<GlassButtonSize>(
            label: 'Size',
            options: GlassButtonSize.values,
            selected: _size,
            labelBuilder: glassButtonSizeLabel,
            onSelect: (GlassButtonSize value) => setState(() => _size = value),
          ),
          ChipsControl<int>(
            label: 'Buttons',
            options: List<int>.generate(_groupLabels.length - 1, (int i) => i + 2),
            selected: _count,
            labelBuilder: (int value) => value.toString(),
            onSelect: (int value) {
              setState(() {
                _count = value;
                _checked = _checked.where((int index) => index < value).toSet();
                if (_checked.isEmpty) _checked = <int>{0};
              });
            },
          ),
          ChipsControl<_Selection>(
            label: 'Selection',
            options: _Selection.values,
            selected: _selection,
            labelBuilder: (_Selection value) => value.label,
            onSelect: (_Selection value) {
              setState(() {
                _selection = value;
                if (value == _Selection.single) {
                  final int first = _checked.isEmpty ? 0 : _checked.reduce((int a, int b) => a < b ? a : b);
                  _checked = <int>{first};
                }
              });
            },
          ),
          RoleControl(
            value: _role,
            onChanged: (ColorRole value) => setState(() => _role = value),
          ),
          DpControl(
            label: 'Gap',
            value: _gap,
            min: 0.0,
            max: 16.0,
            onChanged: (double value) => setState(() => _gap = value),
          ),
          SpeedControl(
            label: 'Checked spring',
            value: _checkedSpeed,
            onChanged: (Speed value) => setState(() => _checkedSpeed = value),
          ),
        ]);
      },
      stage: (BuildContext context, PlaygroundTweaks tweaks) {
        return GlassButtonGroup(
          checked: List<bool>.generate(_count, (int index) => _checked.contains(index)),
          onCheckedChange: (int index, bool isChecked) {
            setState(() {
              if (_selection == _Selection.single) {
                _checked = <int>{index};
              } else if (isChecked) {
                _checked = <int>{..._checked, index};
              } else {
                _checked = <int>{..._checked}..remove(index);
              }
            });
          },
          size: _size,
          colors: GlassButtonGroupColors(
            containerColor: colors.container,
            contentColor: colors.onContainer,
            checkedContainerColor: colors.accent,
            checkedContentColor: colors.onAccent,
          ),
          appearance: tweaks.appearance,
          gap: _gap,
          tintAlpha: tweaks.tintAlpha,
          checkedStiffness: _checkedSpeed.stiffness,
          itemBuilder: (BuildContext context, int index) => Text(_groupLabels[index]),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Icon button
// ---------------------------------------------------------------------------

String _iconButtonWidthLabel(GlassIconButtonWidth width) {
  return switch (width) {
    GlassIconButtonWidth.narrow => 'Narrow',
    GlassIconButtonWidth.standard => 'Default',
    GlassIconButtonWidth.wide => 'Wide',
  };
}

class IconButtonPlaygroundPage extends StatefulWidget {
  const IconButtonPlaygroundPage({super.key});

  @override
  State<IconButtonPlaygroundPage> createState() => _IconButtonPlaygroundPageState();
}

class _IconButtonPlaygroundPageState extends State<IconButtonPlaygroundPage> {
  GlassButtonSize _size = GlassButtonSize.medium;
  GlassIconButtonWidth _width = GlassIconButtonWidth.standard;
  ColorRole _role = ColorRole.primary;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final RoleColors colors = roleColors(scheme, _role);
    return ComponentPlayground(
      title: 'Icon button',
      hint: 'Press one; three in a row to compare.',
      defaultAppearance: GlassSplitButtonDefaults.appearance(_size),
      defaultTintAlpha: GlassSplitButtonDefaults.tintAlpha,
      controls: (BuildContext context, PlaygroundTweaks tweaks) {
        return _controlColumn(<Widget>[
          ChipsControl<GlassButtonSize>(
            label: 'Size',
            options: GlassButtonSize.values,
            selected: _size,
            labelBuilder: glassButtonSizeLabel,
            onSelect: (GlassButtonSize value) => setState(() => _size = value),
          ),
          ChipsControl<GlassIconButtonWidth>(
            label: 'Width',
            options: GlassIconButtonWidth.values,
            selected: _width,
            labelBuilder: _iconButtonWidthLabel,
            onSelect: (GlassIconButtonWidth value) => setState(() => _width = value),
          ),
          RoleControl(
            value: _role,
            onChanged: (ColorRole value) => setState(() => _role = value),
          ),
        ]);
      },
      stage: (BuildContext context, PlaygroundTweaks tweaks) {
        final List<(IconData, String)> icons = <(IconData, String)>[
          (Icons.arrow_back_rounded, 'Back'),
          (Icons.favorite_border_rounded, 'Favorite'),
          (Icons.more_vert_rounded, 'More options'),
        ];
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: <Widget>[
            for (final (IconData icon, String label) in icons)
              GlassIconButton(
                onPressed: () {},
                size: _size,
                width: _width,
                containerColor: colors.container,
                contentColor: colors.onContainer,
                tintAlpha: tweaks.tintAlpha,
                appearance: tweaks.appearance,
                semanticLabel: label,
                child: Icon(icon),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Media controls
// ---------------------------------------------------------------------------

class MediaControlsPlaygroundPage extends StatefulWidget {
  const MediaControlsPlaygroundPage({super.key});

  @override
  State<MediaControlsPlaygroundPage> createState() => _MediaControlsPlaygroundPageState();
}

class _MediaControlsPlaygroundPageState extends State<MediaControlsPlaygroundPage> {
  ColorRole _role = ColorRole.primary;
  double _travelMerge = GlassMediaControlsDefaults.travelMergeRadius;
  Speed _speed = Speed.veryLow;
  bool _playing = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final RoleColors colors = roleColors(scheme, _role);
    return ComponentPlayground(
      title: 'Media controls',
      hint: 'Play to shoot the side buttons out.',
      defaultAppearance: GlassMediaControlsDefaults.appearance,
      defaultTintAlpha: GlassMediaControlsDefaults.tintAlpha,
      controls: (BuildContext context, PlaygroundTweaks tweaks) {
        return _controlColumn(<Widget>[
          RoleControl(
            value: _role,
            onChanged: (ColorRole value) => setState(() => _role = value),
          ),
          DpControl(
            label: 'Travel merge',
            value: _travelMerge,
            min: 0.0,
            max: 120.0,
            onChanged: (double value) => setState(() => _travelMerge = value),
          ),
          SpeedControl(
            label: 'Expansion spring',
            value: _speed,
            onChanged: (Speed value) => setState(() => _speed = value),
          ),
        ]);
      },
      stage: (BuildContext context, PlaygroundTweaks tweaks) {
        return GlassMediaControls(
          playing: _playing,
          onPlayingChange: (bool value) => setState(() => _playing = value),
          onReplay: () {},
          onForward: () {},
          colors: GlassMediaControlsDefaults.colors(
            scheme,
            sideContainerColor: colors.container,
            sideContentColor: colors.onContainer,
            pausedContainerColor: colors.container,
            pausedContentColor: colors.onContainer,
            playingContainerColor: colors.accent,
            playingContentColor: colors.onAccent,
          ),
          appearance: tweaks.appearance,
          travelMergeRadius: _travelMerge,
          tintAlpha: tweaks.tintAlpha,
          expansionStiffness: _speed.stiffness,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// FAB menu
// ---------------------------------------------------------------------------

const List<(IconData, String)> _fabMenuItems = <(IconData, String)>[
  (Icons.palette_rounded, 'Theme color'),
  (Icons.radio_rounded, 'New station'),
  (Icons.music_note_rounded, 'New playlist'),
  (Icons.mic_rounded, 'Record'),
  (Icons.edit_rounded, 'Edit'),
  (Icons.share_rounded, 'Share'),
];

class FabMenuPlaygroundPage extends StatefulWidget {
  const FabMenuPlaygroundPage({super.key});

  @override
  State<FabMenuPlaygroundPage> createState() => _FabMenuPlaygroundPageState();
}

class _FabMenuPlaygroundPageState extends State<FabMenuPlaygroundPage> {
  GlassFabSize _fabSize = GlassFabSize.medium;
  int _count = 3;
  ColorRole _role = ColorRole.primary;
  double _travelMerge = GlassFabMenuDefaults.travelMergeRadius;
  double _stagger = GlassFabMenuDefaults.staggerDelayMillis.toDouble();
  Speed _speed = Speed.veryLow;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final ThemeSettings settings = ThemeSettingsScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ComponentPlayground(
      title: 'FAB menu',
      hint: 'Tap the FAB; Theme color cycles the seed.',
      defaultAppearance: GlassFabMenuDefaults.appearance,
      defaultTintAlpha: GlassFabMenuDefaults.tintAlpha,
      alignment: StageAlignment.bottomEnd,
      controls: (BuildContext context, PlaygroundTweaks tweaks) {
        return _controlColumn(<Widget>[
          ChipsControl<GlassFabSize>(
            label: 'FAB size',
            options: GlassFabSize.values,
            selected: _fabSize,
            labelBuilder: glassFabSizeLabel,
            onSelect: (GlassFabSize value) => setState(() => _fabSize = value),
          ),
          ChipsControl<int>(
            label: 'Items',
            options: List<int>.generate(5, (int i) => i + 2),
            selected: _count,
            labelBuilder: (int value) => value.toString(),
            onSelect: (int value) => setState(() => _count = value),
          ),
          RoleControl(
            value: _role,
            onChanged: (ColorRole value) => setState(() => _role = value),
          ),
          DpControl(
            label: 'Travel merge',
            value: _travelMerge,
            min: 0.0,
            max: 120.0,
            onChanged: (double value) => setState(() => _travelMerge = value),
          ),
          FloatControl(
            label: 'Stagger',
            value: _stagger,
            min: 0.0,
            max: 120.0,
            format: (double value) => '${value.round()}ms',
            onChanged: (double value) => setState(() => _stagger = value),
          ),
          SpeedControl(
            label: 'Expansion spring',
            value: _speed,
            onChanged: (Speed value) => setState(() => _speed = value),
          ),
        ]);
      },
      stage: (BuildContext context, PlaygroundTweaks tweaks) {
        final GlassFabMenuColors colors = switch (_role) {
          ColorRole.primary => GlassFabMenuDefaults.primaryColors(scheme),
          ColorRole.secondary => GlassFabMenuDefaults.secondaryColors(scheme),
          ColorRole.tertiary => GlassFabMenuDefaults.tertiaryColors(scheme),
        };
        return GlassFabMenu(
          expanded: _expanded,
          onExpandedChange: (bool value) => setState(() => _expanded = value),
          colors: colors,
          fabSize: _fabSize,
          appearance: tweaks.appearance,
          travelMergeRadius: _travelMerge,
          tintAlpha: tweaks.tintAlpha,
          staggerDelayMillis: _stagger.round(),
          expansionStiffness: _speed.stiffness,
          items: <GlassFabMenuItem>[
            for (int i = 0; i < _count; i++)
              GlassFabMenuItem(
                icon: Icon(_fabMenuItems[i].$1),
                label: _fabMenuItems[i].$2,
                onTap: () {
                  if (_fabMenuItems[i].$2 == 'Theme color') {
                    settings.nextSeed();
                  } else {
                    setState(() => _expanded = false);
                  }
                },
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Floating toolbar
// ---------------------------------------------------------------------------

class FloatingToolbarPlaygroundPage extends StatefulWidget {
  const FloatingToolbarPlaygroundPage({super.key});

  @override
  State<FloatingToolbarPlaygroundPage> createState() => _FloatingToolbarPlaygroundPageState();
}

class _FloatingToolbarPlaygroundPageState extends State<FloatingToolbarPlaygroundPage> {
  bool _showFab = true;
  bool _recenter = true;
  GlassFabSize _fabSize = GlassFabSize.baseline;
  ColorRole _role = ColorRole.primary;
  double _travelMerge = GlassFloatingToolbarDefaults.travelMergeRadius;
  Speed _speed = Speed.veryLow;
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final RoleColors colors = roleColors(scheme, _role);
    return ComponentPlayground(
      title: 'Floating toolbar',
      hint: 'Tap Home to tuck the FAB in and out.',
      defaultAppearance: GlassFloatingToolbarDefaults.appearance(_fabSize),
      defaultTintAlpha: GlassFloatingToolbarDefaults.tintAlpha,
      alignment: StageAlignment.bottom,
      controls: (BuildContext context, PlaygroundTweaks tweaks) {
        return _controlColumn(<Widget>[
          SwitchControl(
            label: 'FAB out',
            value: _showFab,
            onChanged: (bool value) => setState(() => _showFab = value),
          ),
          SwitchControl(
            label: 'Recenters as the FAB moves',
            value: _recenter,
            onChanged: (bool value) => setState(() => _recenter = value),
          ),
          ChipsControl<GlassFabSize>(
            label: 'FAB size',
            options: GlassFabSize.values,
            selected: _fabSize,
            labelBuilder: glassFabSizeLabel,
            onSelect: (GlassFabSize value) => setState(() => _fabSize = value),
          ),
          RoleControl(
            value: _role,
            onChanged: (ColorRole value) => setState(() => _role = value),
          ),
          DpControl(
            label: 'Travel merge',
            value: _travelMerge,
            min: 0.0,
            max: 120.0,
            onChanged: (double value) => setState(() => _travelMerge = value),
          ),
          SpeedControl(
            label: 'Expansion spring',
            value: _speed,
            onChanged: (Speed value) => setState(() => _speed = value),
          ),
        ]);
      },
      stage: (BuildContext context, PlaygroundTweaks tweaks) {
        return GlassHorizontalFloatingToolbar(
          destinations: const <GlassToolbarDestination>[
            GlassToolbarDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
            GlassToolbarDestination(icon: Icon(Icons.person_rounded), label: 'Profile'),
            GlassToolbarDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
            GlassToolbarDestination(icon: Icon(Icons.chat_bubble_rounded), label: 'Chat'),
          ],
          selectedIndex: _selected,
          onSelected: (int index) {
            setState(() {
              _selected = index;
              if (index == 0) _showFab = !_showFab;
            });
          },
          showFab: _showFab,
          onFabClick: () {},
          colors: GlassFloatingToolbarDefaults.colors(
            scheme,
            toolbarContainerColor: colors.container,
            toolbarContentColor: colors.onContainer,
            fabContainerColor: colors.accent,
            fabContentColor: colors.onAccent,
          ),
          fabSize: _fabSize,
          appearance: tweaks.appearance,
          tintAlpha: tweaks.tintAlpha,
          travelMergeRadius: _travelMerge,
          expansionStiffness: _speed.stiffness,
          recenter: _recenter,
          selectedContainerColor: colors.accent,
          selectedContentColor: colors.onAccent,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Radial menu
// ---------------------------------------------------------------------------

const double _radialTileCorner = 12.0;

/// Room below the grid for the collapsed sheet.
const double _radialGridBottom = 180.0;

class RadialMenuPlaygroundPage extends StatefulWidget {
  const RadialMenuPlaygroundPage({super.key});

  @override
  State<RadialMenuPlaygroundPage> createState() => _RadialMenuPlaygroundPageState();
}

class _RadialMenuPlaygroundPageState extends State<RadialMenuPlaygroundPage> {
  final GlassRadialMenuController _menu = GlassRadialMenuController();
  ColorRole _role = ColorRole.primary;
  double _scrim = 0.85;

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  GlassRadialMenuColors _colors(ColorScheme scheme) {
    final RoleColors colors = roleColors(scheme, _role);
    return GlassRadialMenuDefaults.colors(
      scheme,
      containerColor: colors.container,
      contentColor: colors.onContainer,
      selectedContainerColor: colors.accent,
      selectedContentColor: colors.onAccent,
      scrimColor: Colors.black.withValues(alpha: _scrim),
    );
  }

  List<GlassRadialMenuItem> _items() {
    return <GlassRadialMenuItem>[
      GlassRadialMenuItem(icon: const Icon(Icons.bookmark_outline_rounded), label: 'Save'),
      GlassRadialMenuItem(icon: const Icon(Icons.share_rounded), label: 'Share'),
      GlassRadialMenuItem(icon: const Icon(Icons.image_search_rounded), label: 'Visual search'),
      GlassRadialMenuItem(icon: const Icon(Icons.send_rounded), label: 'Send'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double topInset = MediaQuery.paddingOf(context).top;
    return ComponentPlayground(
      title: 'Radial menu',
      hint: 'Long-press a tile, slide to an action, lift.',
      defaultAppearance: GlassRadialMenuDefaults.appearance,
      defaultTintAlpha: GlassRadialMenuDefaults.tintAlpha,
      fullBleed: true,
      hideBackWith: _menu,
      controls: (BuildContext context, PlaygroundTweaks tweaks) {
        return _controlColumn(<Widget>[
          RoleControl(
            value: _role,
            onChanged: (ColorRole value) => setState(() => _role = value),
          ),
          FloatControl(
            label: 'Scrim',
            value: _scrim,
            min: 0.0,
            max: 1.0,
            format: (double value) => '${(value * 100).round()}%',
            onChanged: (double value) => setState(() => _scrim = value),
          ),
        ]);
      },
      backgroundBuilder: (BuildContext context, PlaygroundTweaks tweaks) {
        return _RadialTiles(menu: _menu, topInset: topInset);
      },
      underlayBuilder: (BuildContext context, PlaygroundTweaks tweaks) {
        return GlassRadialMenuBackdrop(
          controller: _menu,
          colors: _colors(scheme),
          liftedBuilder: (BuildContext context, Object key) {
            return PhotoTile(
              asset: kAlbumArt[key as int],
              corner: _radialTileCorner,
            );
          },
        );
      },
      stage: (BuildContext context, PlaygroundTweaks tweaks) {
        return GlassRadialMenu(
          controller: _menu,
          items: _items(),
          colors: _colors(scheme),
          appearance: tweaks.appearance,
          tintAlpha: tweaks.tintAlpha,
          paintBackdrop: false,
        );
      },
    );
  }
}

/// The album art as long-pressable tiles; a lifted tile hides while the menu
/// draws its copy.
class _RadialTiles extends StatelessWidget {
  const _RadialTiles({required this.menu, required this.topInset});

  final GlassRadialMenuController menu;
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surface,
      child: GridView.builder(
        padding: EdgeInsets.fromLTRB(4, topInset + 4, 4, _radialGridBottom),
        physics: const AlwaysScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          childAspectRatio: 0.8,
        ),
        itemCount: kAlbumArt.length,
        itemBuilder: (BuildContext context, int index) {
          return GlassRadialMenuSource(
            controller: menu,
            sourceKey: index,
            child: AnimatedBuilder(
              animation: menu,
              builder: (BuildContext context, Widget? child) {
                return Opacity(opacity: menu.sourceKey == index ? 0.0 : 1.0, child: child);
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_radialTileCorner),
                child: ColoredBox(
                  color: scheme.surfaceContainerHigh,
                  child: AssetPhoto(kAlbumArt[index]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
