import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'camera_scene.dart';
import 'component_lineup_scene.dart';
import 'media_player_scene.dart';
import 'photos_scene.dart';
import 'pinboard_scene.dart';
import 'playgrounds.dart';
import 'widgets.dart';

/// M3 Expressive's segmented list: big corners on the group's outside, small
/// between rows.
const double _outerCorner = 24.0;
const double _innerCorner = 6.0;
const double _rowGap = 2.0;
const double _leadingSize = 40.0;
const double _screenMargin = 16.0;

class _SceneEntry {
  const _SceneEntry({
    required this.name,
    required this.title,
    required this.description,
    required this.builder,
    this.art,
    this.icon,
  });

  final String name;
  final String title;
  final String description;
  final WidgetBuilder builder;
  final String? art;
  final IconData? icon;
}

final List<_SceneEntry> _prototypes = <_SceneEntry>[
  _SceneEntry(
    name: 'Pinboard',
    title: 'Pinboard',
    description: 'Glass toolbar; long-press a pin for the radial menu.',
    art: 'assets/photos/luffy.webp',
    builder: (_) => const PinboardScene(),
  ),
  _SceneEntry(
    name: 'Photos',
    title: 'Photos',
    description: 'Photo grid; the glass FAB menu swaps palette styles.',
    art: kAlbumGolden,
    builder: (_) => const PhotosScene(),
  ),
  _SceneEntry(
    name: 'MediaPlayer',
    title: 'Media Player',
    description: 'Glass media controls over a looping video, with a wavy seek bar.',
    art: kAlbumPetunia,
    builder: (_) => const MediaPlayerScene(),
  ),
  _SceneEntry(
    name: 'Camera',
    title: 'Camera',
    description: 'A viewfinder zoomed with a glass button group.',
    art: kAlbumPeaks,
    builder: (_) => const CameraScene(),
  ),
];

final List<_SceneEntry> _components = <_SceneEntry>[
  _SceneEntry(
    name: 'Lineup',
    title: 'All components',
    description: 'Every component on one toggle, side by side.',
    icon: Icons.dashboard_rounded,
    builder: (_) => const ComponentLineupScene(),
  ),
  _SceneEntry(
    name: 'SplitButton',
    title: 'Split button',
    description: 'Icon and label, in every size and style.',
    icon: Icons.smart_button_rounded,
    builder: (_) => const SplitButtonPlaygroundPage(),
  ),
  _SceneEntry(
    name: 'ButtonGroup',
    title: 'Button group',
    description: 'Connected toggles, single or multi select.',
    icon: Icons.view_week_rounded,
    builder: (_) => const ButtonGroupPlaygroundPage(),
  ),
  _SceneEntry(
    name: 'IconButton',
    title: 'Icon button',
    description: 'Sizes and widths.',
    icon: Icons.touch_app_rounded,
    builder: (_) => const IconButtonPlaygroundPage(),
  ),
  _SceneEntry(
    name: 'FabMenu',
    title: 'FAB menu',
    description: 'Items bead out of the FAB.',
    icon: Icons.add,
    builder: (_) => const FabMenuPlaygroundPage(),
  ),
  _SceneEntry(
    name: 'FloatingToolbar',
    title: 'Floating toolbar',
    description: 'A pill that tucks its FAB in and out.',
    icon: Icons.call_to_action_rounded,
    builder: (_) => const FloatingToolbarPlaygroundPage(),
  ),
  _SceneEntry(
    name: 'MediaControls',
    title: 'Media controls',
    description: 'Play shoots out replay and forward.',
    icon: Icons.play_arrow_rounded,
    builder: (_) => const MediaControlsPlaygroundPage(),
  ),
  _SceneEntry(
    name: 'RadialMenu',
    title: 'Radial menu',
    description: 'Long-press menu that fans out under the finger.',
    icon: Icons.donut_large_rounded,
    builder: (_) => const RadialMenuPlaygroundPage(),
  ),
];

/// The main screen: the prototypes, then the component pages, each as one
/// segmented list.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  void _open(BuildContext context, _SceneEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: entry.name),
        builder: entry.builder,
      ),
    );
  }

  List<Widget> _section(BuildContext context, String title, List<_SceneEntry> entries) {
    final List<Widget> out = <Widget>[_SectionHeader(title: title)];
    for (int i = 0; i < entries.length; i++) {
      final _SceneEntry entry = entries[i];
      out.add(
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0.0 : _rowGap),
          child: _SegmentedRow(
            key: ValueKey<String>('open-${entry.name}'),
            title: entry.title,
            description: entry.description,
            first: i == 0,
            last: i == entries.length - 1,
            onTap: () => _open(context, entry),
            leading: entry.art != null
                ? ClipOval(
                    child: SizedBox(
                      width: _leadingSize,
                      height: _leadingSize,
                      child: AssetPhoto(entry.art!),
                    ),
                  )
                : Container(
                    width: _leadingSize,
                    height: _leadingSize,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      entry.icon ?? Icons.widgets_rounded,
                      size: 22,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
          ),
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final double bottomInset = math.max(0.0, MediaQuery.paddingOf(context).bottom);
    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(0, 40, 0, 24 + bottomInset),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _screenMargin + 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Material Glass', style: text.displayMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Liquid glass for Material 3 Expressive: prototypes, and every component on its own to tune.',
                    style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _screenMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ..._section(context, 'Prototypes', _prototypes),
                  ..._section(context, 'Components', _components),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 28, 4, 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

class _SegmentedRow extends StatelessWidget {
  const _SegmentedRow({
    super.key,
    required this.title,
    required this.description,
    required this.first,
    required this.last,
    required this.onTap,
    required this.leading,
  });

  final String title;
  final String description;
  final bool first;
  final bool last;
  final VoidCallback onTap;
  final Widget leading;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final BorderRadius radius = BorderRadius.only(
      topLeft: Radius.circular(first ? _outerCorner : _innerCorner),
      topRight: Radius.circular(first ? _outerCorner : _innerCorner),
      bottomLeft: Radius.circular(last ? _outerCorner : _innerCorner),
      bottomRight: Radius.circular(last ? _outerCorner : _innerCorner),
    );
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: <Widget>[
              leading,
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(title, style: text.titleMedium?.copyWith(color: scheme.onSurface)),
                    Text(
                      description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 12),
                child: Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
