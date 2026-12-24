import 'package:flutter/material.dart';

import 'demo/landing.dart';
import 'demo/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialGlassDemo());
}

class MaterialGlassDemo extends StatefulWidget {
  const MaterialGlassDemo({super.key});

  @override
  State<MaterialGlassDemo> createState() => _MaterialGlassDemoState();
}

class _MaterialGlassDemoState extends State<MaterialGlassDemo> {
  final ThemeSettings _settings = ThemeSettings();

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (BuildContext context, Widget? _) {
        final ColorScheme scheme = ColorScheme.fromSeed(
          seedColor: _settings.seed,
          brightness: _settings.dark ? Brightness.dark : Brightness.light,
          dynamicSchemeVariant: _settings.style.variant,
        );
        return ThemeSettingsScope(
          settings: _settings,
          child: MaterialApp(
            title: 'Material Glass',
            debugShowCheckedModeBanner: false,
            theme: buildGlassTheme(scheme),
            themeAnimationDuration: const Duration(milliseconds: 350),
            themeAnimationCurve: Curves.easeInOut,
            home: const LandingScreen(),
          ),
        );
      },
    );
  }
}
