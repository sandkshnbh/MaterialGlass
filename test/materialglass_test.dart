import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:materialglass/materialglass.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: ThemeData(useMaterial3: true),
    home: Scaffold(
      body: GlassScope(
        background: const ColoredBox(color: Color(0xFFE6EFE2)),
        child: child,
      ),
    ),
  );
}

/// Lets the scope's backdrop capture timers run out before the test ends.
Future<void> _settleScope(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 700));
}

class _SpringHost extends StatefulWidget {
  const _SpringHost({super.key});

  @override
  State<_SpringHost> createState() => _SpringHostState();
}

class _SpringHostState extends State<_SpringHost> with SingleTickerProviderStateMixin {
  late final SpringValue spring = SpringValue(this, initial: 0.0);

  @override
  void dispose() {
    spring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  group('GlassAppearance', () {
    test('defaults match the glass tuning', () {
      const GlassAppearance appearance = GlassAppearance();
      expect(appearance.bevelWidth, 20.0);
      expect(appearance.extrusion, 6.0);
      expect(appearance.strength, 100.0);
      expect(appearance.aberration, 32.0);
      expect(appearance.blurRadius, 2.0);
    });

    test('sizes the bevel and extrusion for the piece height', () {
      const GlassAppearance appearance = GlassAppearance();
      final GlassAppearance small = appearance.sizedFor(32.0);
      expect(small.bevelWidth, 6.0);
      expect(small.extrusion, 2.5);
      final GlassAppearance medium = appearance.sizedFor(56.0);
      expect(medium.bevelWidth, 12.0);
      expect(medium.extrusion, 4.0);
      final GlassAppearance large = appearance.sizedFor(96.0);
      expect(large.bevelWidth, 20.0);
      expect(large.extrusion, 6.0);
      final GlassAppearance between = appearance.sizedFor(48.0);
      expect(between.bevelWidth, 10.0);
      expect(between.extrusion, 3.5);
      // Outside the anchors it clamps to the ends.
      expect(appearance.sizedFor(4.0), small);
      expect(appearance.sizedFor(400.0), large);
      // Strength, aberration and blur pass through.
      expect(medium.strength, appearance.strength);
      expect(medium.aberration, appearance.aberration);
      expect(medium.blurRadius, appearance.blurRadius);
    });

    test('copyWith overrides only what is given', () {
      const GlassAppearance base = GlassAppearance();
      final GlassAppearance changed = base.copyWith(blurRadius: 1.0);
      expect(changed.blurRadius, 1.0);
      expect(changed.bevelWidth, base.bevelWidth);
      expect(changed.extrusion, base.extrusion);
      expect(changed.strength, base.strength);
      expect(changed.aberration, base.aberration);
      expect(changed, isNot(base));
      expect(base.copyWith(blurRadius: 1.0), changed);
      expect(base.copyWith(), base);
    });
  });

  group('GlassCorners', () {
    test('resolve flips start and end for RTL and scales', () {
      const GlassCorners corners = GlassCorners.only(
        topLeft: 1.0,
        topRight: 2.0,
        bottomRight: 3.0,
        bottomLeft: 4.0,
      );
      expect(corners.resolve(TextDirection.ltr), <double>[1.0, 2.0, 3.0, 4.0]);
      expect(corners.resolve(TextDirection.rtl), <double>[2.0, 1.0, 4.0, 3.0]);
      expect(corners.resolve(TextDirection.ltr, 2.0), <double>[2.0, 4.0, 6.0, 8.0]);
    });

    test('lerpTo blends every corner', () {
      const GlassCorners a = GlassCorners.all(0.0);
      const GlassCorners b = GlassCorners.all(8.0);
      final GlassCorners half = a.lerpTo(b, 0.5);
      expect(half.topStart, closeTo(4.0, 1e-9));
      expect(half.topEnd, closeTo(4.0, 1e-9));
      expect(half.bottomEnd, closeTo(4.0, 1e-9));
      expect(half.bottomStart, closeTo(4.0, 1e-9));
    });
  });

  group('PressShape', () {
    test('growth is 12% of the piece', () {
      expect(PressShape.scaleFactor, 1.12);
      expect(PressShape.growth(50.0), closeTo(6.0, 1e-9));
    });

    test('scale grows with press and ignores undershoot', () {
      expect(PressShape.scale(0.0), 1.0);
      expect(PressShape.scale(1.0), closeTo(1.12, 1e-9));
      expect(PressShape.scale(-0.5), 1.0);
    });

    test('corner steps with height, clamped at both ends', () {
      expect(PressShape.corner(20.0), 8.0);
      expect(PressShape.corner(32.0), 8.0);
      expect(PressShape.corner(40.0), 12.0);
      expect(PressShape.corner(48.0), closeTo(14.0, 1e-9));
      expect(PressShape.corner(56.0), 16.0);
      expect(PressShape.corner(64.0), 16.0);
      expect(PressShape.corner(96.0), 20.0);
      expect(PressShape.corner(136.0), 24.0);
      expect(PressShape.corner(400.0), 24.0);
    });

    test('a press trade keeps the total length unchanged', () {
      PressTrade trade = pressTrade(
        press: <double>[1.0, 0.0, 1.0],
        shove: <double>[0.0, 0.0, 0.0],
        growth: <double>[6.0, 6.0, 6.0],
      );
      expect(trade.sizes, <double>[6.0, 0.0, 6.0]);
      expect(trade.gaps, <double>[-6.0, -6.0]);

      trade = pressTrade(
        press: <double>[0.0, 1.0, 0.0],
        shove: <double>[0.0, 0.0, 0.0],
        growth: <double>[6.0, 6.0, 6.0],
      );
      expect(trade.sizes, <double>[0.0, 6.0, 0.0]);
      expect(trade.gaps, <double>[-3.0, -3.0]);

      // With lagging shoves the neighbors have not made room yet, so the
      // pressed piece takes the gap and the total stays constant.
      trade = pressTrade(
        press: <double>[0.0, 1.0, 0.0],
        shove: <double>[0.0, 0.5, 0.0],
        growth: <double>[6.0, 6.0, 6.0],
      );
      final double total = trade.sizes.fold<double>(0.0, (double a, double b) => a + b) +
          trade.gaps.fold<double>(0.0, (double a, double b) => a + b);
      expect(total, closeTo(0.0, 1e-9));
      expect(trade.gaps.first, closeTo(-1.5, 1e-9));

      // No neighbors: a single piece just grows.
      final PressTrade single = pressTrade(
        press: <double>[0.4],
        shove: <double>[0.0],
        growth: <double>[4.0],
      );
      expect(single.sizes, <double>[1.6]);
      expect(single.gaps, isEmpty);
    });
  });

  testWidgets('SpringValue springs to its target and snaps', (WidgetTester tester) async {
    final GlobalKey<_SpringHostState> key = GlobalKey<_SpringHostState>();
    await tester.pumpWidget(MaterialApp(home: _SpringHost(key: key)));
    final SpringValue spring = key.currentState!.spring;
    expect(spring.value, 0.0);
    expect(spring.isAnimating, isFalse);

    spring.animateTo(1.0, stiffness: 300.0, dampingRatio: 1.0);
    expect(spring.isAnimating, isTrue);
    for (int i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(spring.value, closeTo(1.0, 0.01));
    expect(spring.isAnimating, isFalse);

    spring.snapTo(0.25);
    expect(spring.value, 0.25);
    expect(spring.isAnimating, isFalse);
  });

  testWidgets('GlassIconButton invokes its callback', (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassIconButton(
            onPressed: () => taps++,
            semanticLabel: 'Back',
            child: const Icon(Icons.arrow_back_rounded),
          ),
        ),
      ),
    );
    expect(find.byType(GlassIconButton), findsOneWidget);
    expect(find.byType(GlassElement), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(taps, 1);
    await _settleScope(tester);
  });

  testWidgets('GlassSplitButton leading press and trailing toggle', (WidgetTester tester) async {
    int leading = 0;
    bool checked = false;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Center(
              child: GlassSplitButton(
                onLeadingClick: () => leading++,
                checked: checked,
                onCheckedChange: (bool value) => setState(() => checked = value),
                icon: const Icon(Icons.send_rounded),
                label: 'Send',
              ),
            );
          },
        ),
      ),
    );
    expect(find.text('Send'), findsOneWidget);
    await tester.tap(find.text('Send'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(leading, 1);

    // Leading, trailing: trailing toggles.
    await tester.tap(find.byType(GlassPressable).at(1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(checked, isTrue);
    await tester.tap(find.byType(GlassPressable).at(1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(checked, isFalse);
    expect(leading, 1);
    await _settleScope(tester);
  });

  testWidgets('GlassSplitButton custom trailing slot reports its state', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    bool checked = false;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Center(
              child: GlassSplitButton(
                onLeadingClick: () {},
                checked: checked,
                onCheckedChange: (bool value) => setState(() => checked = value),
                trailingBuilder: (BuildContext context, double progress, Color color) {
                  return Text(progress > 0.5 ? 'On' : 'Off');
                },
                trailingSemanticLabel: 'Toggle month',
                trailingStateLabel: (bool value) => value ? 'Selected' : 'Not selected',
                semanticLabel: 'Change theme',
              ),
            );
          },
        ),
      ),
    );
    expect(find.bySemanticsLabel('Toggle month'), findsOneWidget);
    await tester.tap(find.text('Off'));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(checked, isTrue);
    expect(find.text('On'), findsOneWidget);
    handle.dispose();
    await _settleScope(tester);
  });

  testWidgets('GlassButtonGroup reports the tapped index and state', (WidgetTester tester) async {
    List<bool> checked = <bool>[true, false, false];
    final List<(int, bool)> changes = <(int, bool)>[];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Center(
              child: GlassButtonGroup(
                checked: checked,
                onCheckedChange: (int index, bool value) {
                  changes.add((index, value));
                  setState(() {
                    checked = List<bool>.generate(3, (int i) => i == index ? value : false);
                  });
                },
                itemBuilder: (BuildContext context, int index) {
                  return Text(<String>['Day', 'Week', 'Month'][index]);
                },
              ),
            );
          },
        ),
      ),
    );
    expect(find.text('Week'), findsOneWidget);
    await tester.tap(find.text('Week'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(changes, <(int, bool)>[(1, true)]);
    expect(checked, <bool>[false, true, false]);
    await _settleScope(tester);
  });

  testWidgets('GlassFabMenu opens, runs an item and closes', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    bool expanded = false;
    int themeTaps = 0;
    int otherTaps = 0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: GlassFabMenu(
                  expanded: expanded,
                  onExpandedChange: (bool value) => setState(() => expanded = value),
                  items: <GlassFabMenuItem>[
                    GlassFabMenuItem(
                      icon: const Icon(Icons.palette_rounded),
                      label: 'Theme color',
                      onTap: () => themeTaps++,
                    ),
                    GlassFabMenuItem(
                      icon: const Icon(Icons.music_note_rounded),
                      label: 'New playlist',
                      onTap: () {
                        otherTaps++;
                        setState(() => expanded = false);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    expect(find.bySemanticsLabel('Open menu'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Open menu'));
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(expanded, isTrue);
    expect(find.text('Theme color'), findsOneWidget);
    expect(find.text('New playlist'), findsOneWidget);

    await tester.tap(find.text('Theme color'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(themeTaps, 1);
    // The caller keeps the menu open after the palette item.
    expect(expanded, isTrue);
    expect(find.bySemanticsLabel('Close menu'), findsOneWidget);

    await tester.tap(find.text('New playlist'));
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(otherTaps, 1);
    expect(expanded, isFalse);
    handle.dispose();
    await _settleScope(tester);
  });

  testWidgets('GlassMediaControls play, replay and forward', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    bool playing = true;
    int replays = 0;
    int forwards = 0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Center(
              child: GlassMediaControls(
                playing: playing,
                onPlayingChange: (bool value) => setState(() => playing = value),
                onReplay: () => replays++,
                onForward: () => forwards++,
              ),
            );
          },
        ),
      ),
    );
    // Let the side buttons spring out.
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.bySemanticsLabel('Pause'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Replay 10 seconds'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.bySemanticsLabel('Forward 10 seconds'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(replays, 1);
    expect(forwards, 1);

    await tester.tap(find.bySemanticsLabel('Pause'));
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(playing, isFalse);
    expect(find.bySemanticsLabel('Play'), findsOneWidget);
    // Paused, the side buttons are tucked away.
    await tester.tap(find.bySemanticsLabel('Replay 10 seconds'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(replays, 1);
    handle.dispose();
    await _settleScope(tester);
  });

  testWidgets('GlassHorizontalFloatingToolbar selects destinations and taps the FAB', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    int selected = 0;
    int fabTaps = 0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Center(
              child: GlassHorizontalFloatingToolbar(
                destinations: const <GlassToolbarDestination>[
                  GlassToolbarDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
                  GlassToolbarDestination(icon: Icon(Icons.person_rounded), label: 'Profile'),
                  GlassToolbarDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
                  GlassToolbarDestination(icon: Icon(Icons.chat_bubble_rounded), label: 'Chat'),
                ],
                selectedIndex: selected,
                onSelected: (int index) => setState(() => selected = index),
                showFab: true,
                onFabClick: () => fabTaps++,
              ),
            );
          },
        ),
      ),
    );
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.tap(find.bySemanticsLabel('Profile'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(selected, 1);
    await tester.tap(find.bySemanticsLabel('Add'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fabTaps, 1);
    handle.dispose();
    await _settleScope(tester);
  });

  testWidgets('GlassElement stays registered in its scope across deactivate and activate', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    bool showFab = true;
    late StateSetter setHostState;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            setHostState = setState;
            return Center(
              child: GlassHorizontalFloatingToolbar(
                destinations: const <GlassToolbarDestination>[
                  GlassToolbarDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
                  GlassToolbarDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
                ],
                selectedIndex: showFab ? 0 : 1,
                onSelected: (int index) {},
                showFab: showFab,
                onFabClick: () {},
              ),
            );
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final GlassScopeState scope = tester.state<GlassScopeState>(find.byType(GlassScope));
    expect(scope.elements.length, 2);
    expect(find.semantics.byLabel('Add'), findsOne);
    setHostState(() => showFab = false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    expect(scope.elements.length, 2);
    expect(find.semantics.byLabel('Add'), findsNothing);
    final GlassElementState fab = scope.elements.firstWhere((GlassElementState e) => e.widget.group != null && e.renderBox?.size == const Size(56.0, 56.0));
    expect(fab.widget.scale, lessThan(0.05));
    setHostState(() => showFab = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    expect(scope.elements.length, 2);
    expect(scope.elements.contains(fab), isTrue);
    expect(fab.widget.scale, greaterThan(0.99));
    expect(find.semantics.byLabel('Add'), findsOne);
    handle.dispose();
    await _settleScope(tester);
  });

  testWidgets('GlassRadialMenu opens on long press, selects by sliding and runs the action', (WidgetTester tester) async {
    final GlassRadialMenuController menu = GlassRadialMenuController();
    int saved = 0;
    await tester.pumpWidget(
      _app(
        Stack(
          children: <Widget>[
            Positioned.fill(
              child: GlassRadialMenuSource(
                controller: menu,
                sourceKey: 'pin-7',
                child: const ColoredBox(color: Color(0xFFDDEBD6)),
              ),
            ),
            Positioned.fill(
              child: GlassRadialMenu(
                controller: menu,
                items: <GlassRadialMenuItem>[
                  GlassRadialMenuItem(
                    icon: const Icon(Icons.bookmark_outline_rounded),
                    label: 'Save',
                    onTap: () => saved++,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(menu.isOpen, isFalse);

    final Offset anchor = tester.getCenter(find.byType(GlassRadialMenu));
    final TestGesture gesture = await tester.startGesture(anchor);
    await tester.pump(const Duration(milliseconds: 650));
    expect(menu.isOpen, isTrue);
    expect(menu.sourceKey, 'pin-7');

    // One item fans straight up above the finger at radius 88.
    await gesture.moveTo(anchor - const Offset(0.0, GlassRadialMenuDefaults.radius));
    await tester.pump(const Duration(milliseconds: 80));
    expect(menu.selectedIndex, 0);

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(saved, 1);
    expect(menu.isOpen, isFalse);
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(menu.sourceKey, isNull);
    menu.dispose();
    await _settleScope(tester);
  });

  testWidgets('GlassScopeController refreshes without errors', (WidgetTester tester) async {
    final GlassScopeController controller = GlassScopeController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlassScope(
            controller: controller,
            background: const ColoredBox(color: Color(0xFFE6EFE2)),
            child: const Center(
              child: GlassIconButton(
                onPressed: _noop,
                child: Icon(Icons.favorite_border_rounded),
              ),
            ),
          ),
        ),
      ),
    );
    await _settleScope(tester);
    await tester.runAsync(() async {
      controller.refresh();
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await _settleScope(tester);
    expect(tester.takeException(), isNull);
  });
}

void _noop() {}
