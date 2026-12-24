import 'dart:async';

import 'package:flutter/material.dart';
import 'package:materialglass/materialglass.dart';

import 'widgets.dart';

/// The zoom stops and how far each one scales the viewfinder. The still is
/// cropped from a photo, so the scales stay modest: much past 3× and it goes
/// soft.
const List<(String, double)> _zoomStops = <(String, double)>[
  ('0.5×', 1.0),
  ('1×', 1.35),
  ('2×', 1.9),
  ('5×', 2.8),
];
const int _startZoom = 1;

const GlassButtonSize _zoomSize = GlassButtonSize.small;
const List<String> _modes = <String>['Video', 'Photo', 'Portrait'];
const int _selectedMode = 1;

const List<Shadow> _labelShadow = <Shadow>[
  Shadow(color: Color(0x99000000), blurRadius: 8.0),
];

const GlassButtonSize _shutterSize = GlassButtonSize.large;

/// A camera's viewfinder: a slowly panning still fills the screen as the live
/// view, with a glass zoom button group over it, above the mode labels and a
/// glass shutter in tertiary. Picking a zoom stop scales the viewfinder on a
/// soft spatial spring, so the image under the glass moves as the selection
/// does.
class CameraScene extends StatefulWidget {
  const CameraScene({super.key});

  @override
  State<CameraScene> createState() => _CameraSceneState();
}

class _CameraSceneState extends State<CameraScene> with TickerProviderStateMixin {
  final GlobalKey<GlassScopeState> _scopeKey = GlobalKey<GlassScopeState>();
  int _zoom = _startZoom;
  late final SpringValue _scale = SpringValue(this, initial: _zoomStops[_startZoom].$2);
  int _lastCaptureMs = 0;
  Timer? _settleTimer;

  @override
  void initState() {
    super.initState();
    _scale.addListener(_onScaleTick);
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    _scale.removeListener(_onScaleTick);
    _scale.dispose();
    super.dispose();
  }

  void _onScaleTick() {
    // Capture the zoomed frame while the spring moves, throttled so the
    // capture never backs up behind the animation.
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastCaptureMs >= 50) {
      _lastCaptureMs = now;
      _scopeKey.currentState?.captureBackdrop();
    }
  }

  void _selectZoom(int index) {
    if (index == _zoom) return;
    setState(() => _zoom = index);
    _scale.animateTo(
      _zoomStops[index].$2,
      stiffness: 200.0,
      dampingRatio: 0.8,
    );
    _scopeKey.currentState?.refreshBackdrop();
    _settleTimer?.cancel();
    _settleTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) _scopeKey.currentState?.refreshBackdrop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double bottomInset = padding.bottom;

    final GlassAppearance zoomAppearance = GlassButtonGroupDefaults.appearance(_zoomSize)
        .copyWith(blurRadius: 1.0);
    final GlassAppearance shutterAppearance = GlassSplitButtonDefaults.appearance(_shutterSize)
        .copyWith(blurRadius: 1.0);
    final GlassAppearance barAppearance = GlassSplitButtonDefaults.appearance(GlassButtonSize.small)
        .copyWith(blurRadius: 1.0);

    return Material(
      color: Colors.black,
      child: GlassScope(
      key: _scopeKey,
      background: ColoredBox(
        color: Colors.black,
        child: ClipRect(
          child: AnimatedBuilder(
            animation: _scale,
            builder: (BuildContext context, Widget? child) {
              return Transform.scale(scale: _scale.value, child: child);
            },
            child: const AssetPhoto(kAlbumPeaks),
          ),
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              GlassButtonGroup(
                checked: List<bool>.generate(_zoomStops.length, (int i) => i == _zoom),
                onCheckedChange: (int index, bool _) => _selectZoom(index),
                size: _zoomSize,
                appearance: zoomAppearance,
                itemBuilder: (BuildContext context, int index) {
                  return Text(_zoomStops[index].$1, textAlign: TextAlign.center);
                },
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < _modes.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 24),
                    Text(
                      _modes[i],
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: i == _selectedMode ? Colors.white : Colors.white.withValues(alpha: 0.7),
                        fontWeight: i == _selectedMode ? FontWeight.w700 : FontWeight.w500,
                        shadows: _labelShadow,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 24),
              GlassIconButton(
                onPressed: () {},
                size: _shutterSize,
                containerColor: scheme.tertiaryContainer,
                contentColor: scheme.onTertiaryContainer,
                appearance: shutterAppearance,
                semanticLabel: 'Shutter',
                child: const SizedBox.shrink(),
              ),
              SizedBox(height: 32 + bottomInset),
            ],
          ),
          Positioned(
            left: 16,
            top: padding.top + 8,
            child: GlassIconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              size: GlassButtonSize.small,
              width: GlassIconButtonWidth.wide,
              appearance: barAppearance,
              semanticLabel: 'Back',
              child: const Icon(Icons.arrow_back_rounded),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
