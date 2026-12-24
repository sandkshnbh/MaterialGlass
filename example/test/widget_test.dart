import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:materialglass_example/demo/theme.dart';
import 'package:materialglass_example/main.dart';

void main() {
  group('ThemeSettings', () {
    test('starts light, tonal spot, on the green seed', () {
      final ThemeSettings settings = ThemeSettings();
      expect(settings.seed, kSeedGreen);
      expect(settings.dark, isFalse);
      expect(settings.style, GlassPaletteStyle.tonalSpot);
      settings.dispose();
    });

    test('nextSeed steps through every seed and wraps', () {
      final ThemeSettings settings = ThemeSettings();
      final List<Color> seen = <Color>[settings.seed];
      for (int i = 1; i < kSeeds.length; i++) {
        settings.nextSeed();
        expect(seen.contains(settings.seed), isFalse);
        seen.add(settings.seed);
      }
      expect(seen.length, kSeeds.length);
      expect(seen.toSet(), kSeeds.toSet());
      // One more step wraps back to where it started.
      settings.nextSeed();
      expect(settings.seed, kSeedGreen);
      settings.dispose();
    });

    test('setters notify once and ignore no-op writes', () {
      final ThemeSettings settings = ThemeSettings();
      int notifications = 0;
      settings.addListener(() => notifications++);

      settings.setSeed(kSeeds.first);
      expect(notifications, 1);
      expect(settings.seed, kSeeds.first);
      settings.setSeed(kSeeds.first);
      expect(notifications, 1);

      settings.setDark(true);
      expect(notifications, 2);
      expect(settings.dark, isTrue);
      settings.setDark(true);
      expect(notifications, 2);

      settings.setStyle(GlassPaletteStyle.vibrant);
      expect(notifications, 3);
      expect(settings.style, GlassPaletteStyle.vibrant);
      settings.setStyle(GlassPaletteStyle.vibrant);
      expect(notifications, 3);
      settings.dispose();
    });

    test('every palette style has a label, description and variant', () {
      for (final GlassPaletteStyle style in GlassPaletteStyle.values) {
        expect(style.label, isNotEmpty);
        expect(style.description, isNotEmpty);
      }
      final Set<DynamicSchemeVariant> variants =
          GlassPaletteStyle.values.map((GlassPaletteStyle s) => s.variant).toSet();
      expect(variants.length, GlassPaletteStyle.values.length);
    });
  });

  testWidgets('landing opens a component playground, theme changes persist, and back returns', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialGlassDemo());
    await tester.pump();
    expect(find.text('Material Glass'), findsOneWidget);
    expect(find.text('Prototypes'), findsOneWidget);
    expect(find.text('Pinboard'), findsOneWidget);
    expect(find.text('Components'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Split button'),
      240.0,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Split button'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();

    expect(find.text('Press either side; the trailing side toggles.'), findsOneWidget);
    expect(find.bySemanticsLabel('Expand controls'), findsOneWidget);

    // Expand the tweaks sheet from its handle.
    await tester.tap(find.bySemanticsLabel('Expand controls'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
    expect(find.bySemanticsLabel('Collapse controls'), findsOneWidget);

    // Change the content chip: the stage label disappears and the icon stays.
    expect(find.text('Send'), findsOneWidget);
    await tester.tap(find.text('Icon'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Send'), findsNothing);

    // Scroll the sheet down to the color section and switch to dark mode.
    final Finder sheetScroll = find.descendant(
      of: find.byType(SingleChildScrollView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Dark theme'),
      220.0,
      scrollable: sheetScroll.first,
    );
    expect(Theme.of(tester.element(find.text('Dark theme'))).brightness, Brightness.light);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(Theme.of(tester.element(find.text('Dark theme'))).brightness, Brightness.dark);

    // Back to the landing screen; the dark theme persists across routes.
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // The landing list keeps its scroll position, so the Split button row is
    // the visible anchor for the route we returned to.
    expect(find.text('Split button'), findsOneWidget);
    expect(find.text('Collapse controls'), findsNothing);
    expect(Theme.of(tester.element(find.text('Split button'))).brightness, Brightness.dark);

    handle.dispose();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  });
}
