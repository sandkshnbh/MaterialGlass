## 1.0.2

* Restore the original Pinboard toolbar behavior: the add FAB tucks into the
  pill on every destination other than Home and comes back out on Home, now
  with its glass surface and accessibility semantics intact after returning.

## 1.0.1

* Fix `GlassElement` staying unregistered from its `GlassScope` after being
  deactivated and reactivated, which made tucked FABs and other glass shapes
  lose their glass surface when they returned.
* Example: the Pinboard toolbar keeps its add FAB visible across destinations.

## 1.0.0

* Initial Flutter/Dart port of Material Glass.
* Real-time refraction, chromatic aberration, rim lighting and tinted glass via
  one portable GLSL fragment shader (`shaders/glass.frag`) with a lightweight
  fallback painter when shaders are unavailable.
* `GlassScope` backdrop capture with grouped `GlassElement` shapes that merge
  and blob together, plus an `underlay` layer for scrims without capture cost.
* Components: `GlassSplitButton`, `GlassButtonGroup`, `GlassIconButton`,
  `GlassFabMenu`, `GlassHorizontalFloatingToolbar`, `GlassMediaControls` and
  `GlassRadialMenu`.
* Shared press geometry (`PressShape`, `pressTrade`), spring motion
  (`SpringValue`, `PressSprings`) and layout helpers (`GlassCustomLayout`).
* Example app with four prototypes (Pinboard, Photos, Media Player, Camera),
  a component lineup, and seven component playgrounds with tweaks sheets, seed
  colors, palette styles and dark mode, built for Android, Linux and the web.
