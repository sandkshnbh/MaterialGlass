import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:materialglass/materialglass.dart';

import 'theme.dart';

/// Album art shipped with the demo (Lorem Picsum photos, Unsplash license).
const List<String> kAlbumArt = <String>[
  'assets/photos/album_turntable.jpg',
  'assets/photos/album_blossom.jpg',
  'assets/photos/album_peaks.jpg',
  'assets/photos/album_concert.jpg',
  'assets/photos/album_petunia.jpg',
  'assets/photos/album_contrail.jpg',
  'assets/photos/album_dunes.jpg',
  'assets/photos/album_guitar.jpg',
  'assets/photos/album_gull.jpg',
  'assets/photos/album_bokeh.jpg',
  'assets/photos/album_balloon.jpg',
  'assets/photos/album_dandelion.jpg',
  'assets/photos/album_golden.jpg',
  'assets/photos/album_lanterns.jpg',
  'assets/photos/album_branches.jpg',
  'assets/photos/album_tide.jpg',
];

const String kAlbumGolden = 'assets/photos/album_golden.jpg';
const String kAlbumPetunia = 'assets/photos/album_petunia.jpg';
const String kAlbumPeaks = 'assets/photos/album_peaks.jpg';
const String kAlbumLanterns = 'assets/photos/album_lanterns.jpg';

/// One Piece, Pokémon and Yu-Gi-Oh! fan art, for the pinboard prototype only.
const List<String> kPinboardArt = <String>[
  'assets/photos/chopper.webp',
  'assets/photos/luffy.webp',
  'assets/photos/nami.webp',
  'assets/photos/sanji.webp',
  'assets/photos/usopp.webp',
  'assets/photos/zoro.webp',
  'assets/photos/arcanine.webp',
  'assets/photos/dragonite.webp',
  'assets/photos/gengar.webp',
  'assets/photos/gyrados.webp',
  'assets/photos/lugia.webp',
  'assets/photos/meowth.webp',
  'assets/photos/totodile.webp',
  'assets/photos/yugi.webp',
];

/// The feed: everything, then the same set once more.
final List<String> kFeedArt = <String>[...kPinboardArt, ...kPinboardArt];

/// An asset image that asks the nearest [GlassScope] to capture its backdrop
/// once the picture has actually decoded.
class AssetPhoto extends StatefulWidget {
  const AssetPhoto(
    this.asset, {
    super.key,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
  });

  final String asset;
  final BoxFit fit;
  final Alignment alignment;

  @override
  State<AssetPhoto> createState() => _AssetPhotoState();
}

class _AssetPhotoState extends State<AssetPhoto> {
  GlassScopeState? _scope;
  bool _refreshed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = GlassScope.maybeOf(context);
  }

  @override
  void didUpdateWidget(covariant AssetPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset) _refreshed = false;
  }

  void _refreshOnce() {
    if (_refreshed) return;
    _refreshed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scope?.refreshBackdrop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Image.asset(
      widget.asset,
      fit: widget.fit,
      alignment: widget.alignment,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      frameBuilder: (BuildContext context, Widget child, int? frame, bool wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) _refreshOnce();
        return child;
      },
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
        return ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: Center(
            child: Icon(Icons.broken_image_outlined, color: scheme.onSurfaceVariant),
          ),
        );
      },
    );
  }
}

/// A rounded photo tile used by the pinboard and the radial menu playground.
class PhotoTile extends StatelessWidget {
  const PhotoTile({
    super.key,
    required this.asset,
    this.tintIndex = 0,
    this.corner = 12.0,
    this.aspectRatio = 0.8,
  });

  final String asset;
  final int tintIndex;
  final double corner;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<Color> placeholders = <Color>[
      scheme.primaryContainer,
      scheme.secondaryContainer,
      scheme.tertiaryContainer,
      scheme.surfaceContainerHighest,
    ];
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(corner),
        child: ColoredBox(
          color: placeholders[tintIndex % placeholders.length],
          child: AssetPhoto(asset),
        ),
      ),
    );
  }
}

/// A plain backdrop in theme colors: surface with a centered grid of dots.
class DotGrid extends StatelessWidget {
  const DotGrid({super.key, this.dotColor});

  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _DotGridPainter(
        background: scheme.surface,
        dotColor: dotColor ?? scheme.primary,
        spacing: 24.0,
        radius: 2.0,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter({
    required this.background,
    required this.dotColor,
    required this.spacing,
    required this.radius,
  });

  final Color background;
  final Color dotColor;
  final double spacing;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final Paint dot = Paint()..color = dotColor;
    // Centered, so the dots sit symmetrically under centered controls.
    final double startX = (size.width / 2.0) % spacing;
    final double startY = (size.height / 2.0) % spacing;
    for (double y = startY; y < size.height; y += spacing) {
      for (double x = startX; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), radius, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) {
    return oldDelegate.background != background ||
        oldDelegate.dotColor != dotColor ||
        oldDelegate.spacing != spacing ||
        oldDelegate.radius != radius;
  }
}

/// Diagonal bands of the scheme's accent roles. The straight edges show how
/// the glass bends the backdrop.
class StripesBackground extends StatelessWidget {
  const StripesBackground({super.key, this.width = 36.0});

  final double width;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _StripesPainter(
        background: scheme.surface,
        colors: <Color>[
          scheme.primary,
          scheme.primaryContainer,
          scheme.secondary,
          scheme.secondaryContainer,
          scheme.tertiary,
          scheme.tertiaryContainer,
        ],
        band: width,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _StripesPainter extends CustomPainter {
  const _StripesPainter({required this.background, required this.colors, required this.band});

  final Color background;
  final List<Color> colors;
  final double band;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final double diagonal = math.sqrt(size.width * size.width + size.height * size.height);
    canvas.save();
    canvas.translate(size.width / 2.0, size.height / 2.0);
    canvas.rotate(-math.pi / 6.0);
    double x = -diagonal / 2.0;
    int i = 0;
    while (x < diagonal / 2.0) {
      canvas.drawRect(
        Rect.fromLTWH(x, -diagonal / 2.0, band + 1.0, diagonal),
        Paint()..color = colors[i % colors.length],
      );
      x += band;
      i++;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StripesPainter oldDelegate) {
    return oldDelegate.background != background ||
        oldDelegate.band != band ||
        !_sameColors(oldDelegate.colors, colors);
  }

  static bool _sameColors(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

// ---------------------------------------------------------------------------
// Shared playground controls and color helpers
// ---------------------------------------------------------------------------

/// M3's named spring stiffnesses, for the springs' speed chips.
enum Speed {
  veryLow('Very low', 50.0),
  low('Low', 200.0),
  mediumLow('Medium low', 400.0),
  medium('Medium', 1500.0);

  const Speed(this.label, this.stiffness);

  final String label;
  final double stiffness;
}

/// Which family of color roles a component takes its tint from.
enum ColorRole {
  primary('Primary'),
  secondary('Secondary'),
  tertiary('Tertiary');

  const ColorRole(this.label);

  final String label;
}

class RoleColors {
  const RoleColors({
    required this.container,
    required this.onContainer,
    required this.accent,
    required this.onAccent,
  });

  final Color container;
  final Color onContainer;
  final Color accent;
  final Color onAccent;
}

/// The components' color rule: [container] tints the resting glass with
/// [onContainer] on it, and [accent] (with [onAccent]) marks the active piece.
RoleColors roleColors(ColorScheme scheme, ColorRole role) {
  return switch (role) {
    ColorRole.primary => RoleColors(
      container: scheme.primaryContainer,
      onContainer: scheme.onPrimaryContainer,
      accent: scheme.primary,
      onAccent: scheme.onPrimary,
    ),
    ColorRole.secondary => RoleColors(
      container: scheme.secondaryContainer,
      onContainer: scheme.onSecondaryContainer,
      accent: scheme.secondary,
      onAccent: scheme.onSecondary,
    ),
    ColorRole.tertiary => RoleColors(
      container: scheme.tertiaryContainer,
      onContainer: scheme.onTertiaryContainer,
      accent: scheme.tertiary,
      onAccent: scheme.onTertiary,
    ),
  };
}

String glassButtonSizeLabel(GlassButtonSize size) {
  return switch (size) {
    GlassButtonSize.extraSmall => 'XS',
    GlassButtonSize.small => 'S',
    GlassButtonSize.medium => 'M',
    GlassButtonSize.large => 'L',
    GlassButtonSize.extraLarge => 'XL',
  };
}

String glassFabSizeLabel(GlassFabSize size) {
  return switch (size) {
    GlassFabSize.baseline => 'Baseline',
    GlassFabSize.medium => 'Medium',
    GlassFabSize.large => 'Large',
  };
}

String formatTime(double milliseconds) {
  final int total = (milliseconds / 1000.0).floor().clamp(0, 1 << 40);
  final int h = total ~/ 3600;
  final int m = (total % 3600) ~/ 60;
  final int s = total % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

// ---------------------------------------------------------------------------
// Controls used in the tweaks sheets (and the seed swatches in Media Player)
// ---------------------------------------------------------------------------

/// A labeled row of filter chips, one of [options] selected.
class ChipsControl<T> extends StatelessWidget {
  const ChipsControl({
    super.key,
    this.label,
    required this.options,
    required this.selected,
    required this.labelBuilder,
    required this.onSelect,
  });

  final String? label;
  final List<T> options;
  final T selected;
  final String Function(T) labelBuilder;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (label != null) ...<Widget>[
          Text(label!, style: text.titleMedium),
          const SizedBox(height: 4),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < options.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 8),
                FilterChip(
                  selected: options[i] == selected,
                  onSelected: (_) => onSelect(options[i]),
                  label: Text(labelBuilder(options[i])),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class SwitchControl extends StatelessWidget {
  const SwitchControl({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      toggled: value,
      onTap: () => onChanged(!value),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48.0),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(label, style: Theme.of(context).textTheme.titleMedium)),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

class FloatControl extends StatelessWidget {
  const FloatControl({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.format,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String Function(double) format;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text(label, style: text.titleMedium)),
            Text(
              format(value),
              style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          label: label,
          semanticFormatterCallback: format,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class DpControl extends StatelessWidget {
  const DpControl({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    this.decimals = 0,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int decimals;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return FloatControl(
      label: label,
      value: value,
      min: min,
      max: max,
      format: (double v) => '${v.toStringAsFixed(decimals)}dp',
      onChanged: onChanged,
    );
  }
}

class SpeedControl extends StatelessWidget {
  const SpeedControl({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final Speed value;
  final ValueChanged<Speed> onChanged;

  @override
  Widget build(BuildContext context) {
    return ChipsControl<Speed>(
      label: label,
      options: Speed.values,
      selected: value,
      labelBuilder: (Speed s) => s.label,
      onSelect: onChanged,
    );
  }
}

class RoleControl extends StatelessWidget {
  const RoleControl({super.key, required this.value, required this.onChanged});

  final ColorRole value;
  final ValueChanged<ColorRole> onChanged;

  @override
  Widget build(BuildContext context) {
    return ChipsControl<ColorRole>(
      label: 'Color',
      options: ColorRole.values,
      selected: value,
      labelBuilder: (ColorRole r) => r.label,
      onSelect: onChanged,
    );
  }
}

/// A row of the seed colors. The selected swatch gets an outline ring.
class SeedSelector extends StatelessWidget {
  const SeedSelector({super.key, required this.seed, required this.onSeedChange});

  final Color seed;
  final ValueChanged<Color> onSeedChange;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (int i = 0; i < kSeeds.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            _SeedSwatch(
              color: kSeeds[i],
              label: kSeedNames[i],
              selected: kSeeds[i] == seed,
              onTap: () => onSeedChange(kSeeds[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _SeedSwatch extends StatelessWidget {
  const _SeedSwatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              width: 40,
              height: 40,
              padding: EdgeInsets.all(selected ? 6 : 0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(
                  color: selected ? scheme.onSurface : scheme.outlineVariant.withValues(alpha: 0.6),
                  width: selected ? 3 : 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The accent roles side by side, to see what the palette style does to them.
class RoleSwatches extends StatelessWidget {
  const RoleSwatches({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme s = Theme.of(context).colorScheme;
    final List<(String, Color, Color)> roles = <(String, Color, Color)>[
      ('Primary', s.primary, s.primaryContainer),
      ('Secondary', s.secondary, s.secondaryContainer),
      ('Tertiary', s.tertiary, s.tertiaryContainer),
    ];
    final TextTheme text = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        for (int i = 0; i < roles.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 40,
                    child: Row(
                      children: <Widget>[
                        Expanded(child: ColoredBox(color: roles[i].$2)),
                        Expanded(child: ColoredBox(color: roles[i].$3)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  roles[i].$1,
                  style: text.labelMedium?.copyWith(color: s.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// A compact, accessible back button for ordinary (non-glass) surfaces.
class DemoBackButton extends StatelessWidget {
  const DemoBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return IconButton(
      onPressed: onPressed,
      tooltip: 'Back',
      icon: const Icon(Icons.arrow_back_rounded),
      style: IconButton.styleFrom(
        backgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: scheme.onSurface,
        minimumSize: const Size(44, 44),
      ),
    );
  }
}
