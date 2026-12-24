import 'package:flutter/material.dart';

/// Seed colors to pick from. The demo is web-first, so there is no wallpaper
/// seed; every theme starts from one of these.
const Color kSeedGreen = Color(0xFF4CAF50);
const List<Color> kSeeds = <Color>[
  Color(0xFF3F6FD8), // blue
  Color(0xFF009688), // teal
  kSeedGreen,
  Color(0xFFFFC107), // amber
  Color(0xFFFF7043), // coral
  Color(0xFFE91E63), // pink
  Color(0xFF7E57C2), // purple
];

const List<String> kSeedNames = <String>[
  'Blue seed',
  'Teal seed',
  'Green seed',
  'Amber seed',
  'Coral seed',
  'Pink seed',
  'Purple seed',
];

/// Material's ways of building a scheme from one seed, calmest first. Tonal
/// spot is what Android runs on the wallpaper.
enum GlassPaletteStyle {
  monochrome(
    'Monochrome',
    'Grayscale. The seed is ignored.',
    DynamicSchemeVariant.monochrome,
  ),
  neutral(
    'Neutral',
    'Near-grayscale, a hint of the seed.',
    DynamicSchemeVariant.neutral,
  ),
  tonalSpot(
    'Tonal spot',
    "Material You's default: calm, secondary and tertiary close to primary.",
    DynamicSchemeVariant.tonalSpot,
  ),
  content(
    'Content',
    'Primary is the seed itself; the rest follow its hue.',
    DynamicSchemeVariant.content,
  ),
  fidelity(
    'Fidelity',
    "Like Content, keeping the seed's chroma in the containers too.",
    DynamicSchemeVariant.fidelity,
  ),
  vibrant(
    'Vibrant',
    'Higher chroma, hues pushed a little apart.',
    DynamicSchemeVariant.vibrant,
  ),
  expressive(
    'Expressive',
    'Hues rotated well away from the seed: playful accents.',
    DynamicSchemeVariant.expressive,
  ),
  rainbow(
    'Rainbow',
    'Colorful accents over neutral surfaces.',
    DynamicSchemeVariant.rainbow,
  ),
  fruitSalad(
    'Fruit salad',
    'Primary and secondary rotated off the seed: loud and fruity.',
    DynamicSchemeVariant.fruitSalad,
  );

  const GlassPaletteStyle(this.label, this.description, this.variant);

  final String label;
  final String description;
  final DynamicSchemeVariant variant;
}

/// The app's one theme state. Every prototype and component page reads it
/// through [ThemeSettingsScope], and their controls write it, so a palette
/// set in one carries into the next.
class ThemeSettings extends ChangeNotifier {
  Color seed = kSeedGreen;
  bool dark = false;
  GlassPaletteStyle style = GlassPaletteStyle.tonalSpot;

  /// Steps [seed] to the next of [kSeeds], wrapping around.
  void nextSeed() {
    final int index = kSeeds.indexOf(seed);
    setSeed(kSeeds[(index + 1) % kSeeds.length]);
  }

  void setSeed(Color value) {
    if (seed == value) return;
    seed = value;
    notifyListeners();
  }

  void setDark(bool value) {
    if (dark == value) return;
    dark = value;
    notifyListeners();
  }

  void setStyle(GlassPaletteStyle value) {
    if (style == value) return;
    style = value;
    notifyListeners();
  }
}

/// Makes [ThemeSettings] available to every page.
class ThemeSettingsScope extends InheritedNotifier<ThemeSettings> {
  const ThemeSettingsScope({
    super.key,
    required ThemeSettings settings,
    required super.child,
  }) : super(notifier: settings);

  static ThemeSettings of(BuildContext context) {
    final ThemeSettingsScope? scope = context.dependOnInheritedWidgetOfExactType<ThemeSettingsScope>();
    assert(scope != null, 'No ThemeSettingsScope found in context');
    return scope!.notifier!;
  }
}

/// Builds the Material 3 theme in Google Sans Flex with the palette roles the
/// glass components read.
ThemeData buildGlassTheme(ColorScheme scheme) {
  TextStyle style(
    TextStyle? base,
    double size,
    double height,
    FontWeight weight, {
    double letterSpacing = 0.0,
  }) {
    return (base ?? const TextStyle()).copyWith(
      fontSize: size,
      height: height,
      fontWeight: weight,
      letterSpacing: letterSpacing,
      color: scheme.onSurface,
    );
  }

  final ThemeData seed = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'GoogleSans',
  );
  final TextTheme base = seed.textTheme;

  final TextTheme text = base.copyWith(
    displayLarge: style(base.displayLarge, 57, 64 / 57, FontWeight.w500, letterSpacing: -0.25),
    displayMedium: style(base.displayMedium, 45, 52 / 45, FontWeight.w600, letterSpacing: -0.4),
    displaySmall: style(base.displaySmall, 36, 44 / 36, FontWeight.w600, letterSpacing: 0),
    headlineLarge: style(base.headlineLarge, 32, 40 / 32, FontWeight.w500),
    headlineMedium: style(base.headlineMedium, 28, 36 / 28, FontWeight.w500),
    headlineSmall: style(base.headlineSmall, 24, 32 / 24, FontWeight.w500),
    titleLarge: style(base.titleLarge, 22, 28 / 22, FontWeight.w500),
    titleMedium: style(base.titleMedium, 16, 24 / 16, FontWeight.w500, letterSpacing: 0.15),
    titleSmall: style(base.titleSmall, 14, 20 / 14, FontWeight.w500, letterSpacing: 0.1),
    bodyLarge: style(base.bodyLarge, 16, 24 / 16, FontWeight.w400, letterSpacing: 0.15),
    bodyMedium: style(base.bodyMedium, 14, 20 / 14, FontWeight.w400, letterSpacing: 0.25),
    bodySmall: style(base.bodySmall, 12, 16 / 12, FontWeight.w400, letterSpacing: 0.4),
    labelLarge: style(base.labelLarge, 14, 20 / 14, FontWeight.w500, letterSpacing: 0.1),
    labelMedium: style(base.labelMedium, 12, 16 / 12, FontWeight.w500, letterSpacing: 0.5),
    labelSmall: base.labelSmall?.copyWith(
      fontFamily: 'PlexMono',
      fontSize: 11,
      height: 16 / 11,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.5,
      color: scheme.onSurfaceVariant,
    ),
  );

  return seed.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    canvasColor: scheme.surface,
    textTheme: text,
    dividerColor: scheme.outlineVariant,
    splashFactory: InkSparkle.splashFactory,
    sliderTheme: seed.sliderTheme.copyWith(
      trackHeight: 6,
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.surfaceContainerHighest,
      thumbColor: scheme.primary,
      overlayColor: scheme.primary.withValues(alpha: 0.12),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        return states.contains(WidgetState.selected) ? scheme.onPrimary : scheme.outline;
      }),
      trackColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        return states.contains(WidgetState.selected) ? scheme.primary : scheme.surfaceContainerHighest;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        return states.contains(WidgetState.selected) ? scheme.primary : scheme.outline;
      }),
    ),
    chipTheme: seed.chipTheme.copyWith(
      labelStyle: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
      secondaryLabelStyle: text.labelLarge?.copyWith(color: scheme.onSecondaryContainer),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: BorderSide(color: scheme.outlineVariant),
      selectedColor: scheme.secondaryContainer,
      backgroundColor: scheme.surface,
      checkmarkColor: scheme.onSecondaryContainer,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      labelPadding: const EdgeInsets.symmetric(horizontal: 8),
    ),
  );
}
