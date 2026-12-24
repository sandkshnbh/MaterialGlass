# Material Glass

Liquid glass components for Flutter, inspired by Material 3 Expressive. A Flutter/Dart port of [Rikin Marfatia's Material Glass](https://github.com/Rahkeen/MaterialGlass) Android/Compose exploration.

[![Live demo](https://img.shields.io/badge/demo-live-4CAF50)](https://sandkshnbh.github.io/MaterialGlass/)
[![pub.dev](https://img.shields.io/badge/pub.dev-materialglass-0175C2)](https://pub.dev/packages/materialglass)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

<a href="https://sandkshnbh.github.io/MaterialGlass/"><img src="https://raw.githubusercontent.com/sandkshnbh/MaterialGlass/main/doc/screenshots/landing.png" alt="Material Glass demo landing screen" width="720"></a>

**Try it live:** [sandkshnbh.github.io/MaterialGlass](https://sandkshnbh.github.io/MaterialGlass/) — prototypes, a component lineup, and a playground per component with live tweaks for size, style, glass appearance, palette seed, palette style and dark mode.

| Pinboard prototype | Split button playground |
| --- | --- |
| <img src="https://raw.githubusercontent.com/sandkshnbh/MaterialGlass/main/doc/screenshots/pinboard.png" alt="Pinboard prototype with glass floating toolbar" width="420"> | <img src="https://raw.githubusercontent.com/sandkshnbh/MaterialGlass/main/doc/screenshots/playground.png" alt="Split button playground with tweaks sheet" width="420"> |

## Features

- **Real glass, not just blur.** A portable GLSL fragment shader (`shaders/glass.frag`) computes real-time refraction of the captured backdrop, chromatic aberration, a rim light, and tinted glass with a beveled, extruded look.
- **One shader, every platform.** Built on `FragmentProgram` and `RenderRepaintBoundary.toImage` with no platform plugins or web-only/Android-only dependencies. Runs on Android, Linux and the web (and other Flutter targets that support fragment shaders).
- **Liquid grouping.** Glass elements in a `GlassGroup` merge, separate and blob together as they travel or toggle, with a spring-driven press that inflates the piece without shifting its neighbors.
- **Material 3 Expressive motion.** Shared press geometry (`PressShape`, `PressTrade`), springs (`SpringValue`, `PressSprings`), and layout hooks (`GlassCustomLayout`, `GlassPressable`) animate shape and position in layout and paint.
- **Portable fallback.** When fragment shaders are unavailable (for example in a stripped-down environment), the scope draws a lightweight tinted rounded-rect fallback instead of failing.

## Components

| Component | What it does |
| --- | --- |
| `GlassSplitButton` | Expressive split button: leading action plus a trailing toggle with a springy checked state. |
| `GlassButtonGroup` | Connected toggle buttons, single or multi select, with a sliding selection pill. |
| `GlassIconButton` | Glass icon button in five sizes and three widths (narrow, standard, wide). |
| `GlassFabMenu` | A FAB whose menu items bead out, stagger in and merge back into the FAB. |
| `GlassHorizontalFloatingToolbar` | Floating pill with destinations, a sliding selection pill, and a FAB that tucks in and out. |
| `GlassMediaControls` | Play button that shoots out replay and forward buttons while playing. |
| `GlassRadialMenu` | Long-press radial menu that fans out under the finger; slide to select, lift to run. |

All components read Material 3 colors from the ambient `Theme`, accept per-component color overrides and a `GlassAppearance`, and expose semantic labels.

## Getting started

Add the package to your `pubspec.yaml` (or depend on it from a path/git checkout while trying it out):

```yaml
dependencies:
  flutter:
    sdk: flutter
  materialglass: ^1.0.0
```

```dart
import 'package:flutter/material.dart';
import 'package:materialglass/materialglass.dart';
```

## Usage

Wrap the area that should host glass in a `GlassScope`. Put the content the glass should refract in `background`, and the glass controls in `child`:

```dart
class GlassSample extends StatefulWidget {
  const GlassSample({super.key});

  @override
  State<GlassSample> createState() => _GlassSampleState();
}

class _GlassSampleState extends State<GlassSample> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GlassScope(
        // Keep the background widget's identity stable (const or hoisted) so
        // the backdrop is not re-captured on every rebuild.
        background: const _Backdrop(),
        child: Center(
          child: GlassSplitButton(
            icon: const Icon(Icons.send_rounded),
            label: 'Send',
            checked: _checked,
            onLeadingClick: () {},
            onCheckedChange: (bool value) => setState(() => _checked = value),
          ),
        ),
      ),
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFFFE8C2), Color(0xFFB7E0D8), Color(0xFF9DB8F5)],
        ),
      ),
      child: Center(
        child: FlutterLogo(size: 280),
      ),
    );
  }
}
```

### Glass appearance

`GlassAppearance` tunes the glass itself:

```dart
const GlassScope(
  appearance: GlassAppearance(
    bevelWidth: 20.0, // width of the refracting bevel
    extrusion: 6.0, // how far the glass is lifted off the backdrop
    strength: 100.0, // refraction displacement multiplier
    aberration: 32.0, // chromatic split in logical pixels
    blurRadius: 2.0, // backdrop blur before refraction
  ),
  background: SizedBox.expand(),
  child: SizedBox(),
);
```

Each component also exposes `appearance` to override the scope default, and `tintAlpha` to control how strongly its container color tints the glass. `GlassSplitButtonDefaults.appearance(size)`, `GlassButtonGroupDefaults.appearance(size)`, `GlassFloatingToolbarDefaults.appearance(fabSize)`, `GlassFabMenuDefaults.appearance`, `GlassMediaControlsDefaults.appearance` and `GlassRadialMenuDefaults.appearance` scale the bevel and extrusion to the component's height.

### Radial menu

`GlassRadialMenu` is hosted above the content, and `GlassRadialMenuSource` turns a long press on its child into a radial menu anchor:

```dart
final GlassRadialMenuController menu = GlassRadialMenuController();

Stack(
  children: <Widget>[
    Positioned.fill(
      child: GlassRadialMenuSource(
        controller: menu,
        sourceKey: 'pin-7',
        child: const PinCard(),
      ),
    ),
    Positioned.fill(
      child: GlassRadialMenu(
        controller: menu,
        items: <GlassRadialMenuItem>[
          GlassRadialMenuItem(
            icon: const Icon(Icons.bookmark_outline_rounded),
            label: 'Save',
            onTap: () => save(),
          ),
        ],
      ),
    ),
  ],
);
```

For full-bleed pages, put `GlassRadialMenuBackdrop` (the scrim and lifted tile) and `GlassRadialMenu(paintBackdrop: false)` in `GlassScope.underlay` so they animate above the captured backdrop without capture cost.

### Backdrop capture

The scope captures `background` as a `RepaintBoundary` image, batches up to 8 shapes per `GlassGroup`, and re-captures when the background, layout, theme, media query, or directionality change, on scroll notifications, and after 180 ms / 650 ms settling delays. Additional controls:

- `refreshInterval`: periodically capture while the background animates (for example a looping video).
- `GlassScopeController.refresh()` / `GlassScope.of(context).refreshBackdrop()`: request a fresh capture.
- `GlassScope.of(context).captureBackdrop()`: request a capture now without the trailing settle retries (cheap to call from a throttled animation callback).

### Theming

All components use the ambient Material 3 `ColorScheme`, so any seed color, `DynamicSchemeVariant`, brightness or `ThemeData` text theme applies automatically. The demo shows how `ColorScheme.fromSeed` with Material 3 dynamic scheme variants, a shared seed across screens and a font pairing (Google Sans Flex + IBM Plex Mono) work together.

## Example

The `example/` app is the live demo source: four full prototypes (Pinboard, Photos, Media Player, Camera), the component lineup, and seven component playgrounds. It builds for Android, Linux and the web.

```bash
cd example
flutter pub get
flutter run -d chrome            # web
flutter run -d linux             # Linux desktop
flutter build web --release --base-href /MaterialGlass/
```

## How it works

`GlassScope` keeps a `RepaintBoundary` around `background` and captures it to a `ui.Image`. Foreground `GlassElement` widgets register their rounded-rect shapes with the scope; the overlay `CustomPainter` groups them, draws connected blobs for shapes that merge, tessellates each shape into triangles with bevel and rim attributes, and passes the captured backdrop, shape uniforms (117 floats) and a `FragmentShader` program to the GPU via `shaders/glass.frag`. Content inside `GlassElement` is drawn normally on top of the glass, so icons and labels stay crisp.

## Credits

Material Glass was created as an Android/Jetpack Compose exploration by [Rikin Marfatia](https://github.com/Rahkeen) ([upstream repository](https://github.com/Rahkeen/MaterialGlass)). This package is an independent Flutter/Dart port of its components, shader approach, defaults and demo scenes, including the original MIT license and third-party credits. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## License

MIT. See [LICENSE](LICENSE).
