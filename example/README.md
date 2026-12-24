# Material Glass demo

Flutter demo and component playground for the [`materialglass`](../) package.

**Live demo:** [sandkshnbh.github.io/MaterialGlass](https://sandkshnbh.github.io/MaterialGlass/)

## What's inside

- **Prototypes**
  - **Pinboard** — glass floating toolbar (Home, Search, Me, notifications, add FAB) over a photo pinboard; long-press a pin to open the radial menu (Save, Share, Visual search, Send).
  - **Photos** — photo grid with a glass split button for theme color, month selection and dark mode, plus a glass FAB menu that cycles palette styles.
  - **Media Player** — glass media controls (replay 10s, play/pause, forward 10s) over animated album art, with seed color swatches.
  - **Camera** — viewfinder with a glass button group (0.5×, 1×, 2×, 5×) and a glass shutter, refreshing the backdrop capture while zooming.
- **All components** — every component on one toggle, side by side.
- **Component playgrounds** — Split button, Button group, Icon button, FAB menu, Floating toolbar, Media controls and Radial menu. Each has a stage, a draggable tweaks sheet with component options, glass appearance and tint sliders, shared color settings (dark theme, seed color, palette style, role swatches) and backdrop choice. Settings persist across pages.

## Run it

```bash
flutter pub get
flutter run -d chrome        # or: -d linux, -d android
```

Build the web demo:

```bash
flutter build web --release --base-href /MaterialGlass/
```

The GitHub Actions workflow in `../.github/workflows/deploy.yml` builds this app and deploys it to GitHub Pages on every push to `main`.

## Tests

```bash
flutter test
```

Covers the theme settings (seed cycling, dark mode, palette styles) and a navigation flow: landing → Split button playground → expand controls → change content → enable dark mode → back with the dark theme persisted.
