import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:materialglass/materialglass.dart';

import 'theme.dart';
import 'widgets.dart';

const double _screenMargin = 24.0;
const double _playbackTopPad = 24.0;
const double _wavyHeight = 48.0;
const double _timeGap = 4.0;
const double _timeHeight = 20.0;
const double _sectionGap = 24.0;
const double _seedHeight = 44.0;
const double _playbackBottomPad = 24.0;
const double _playbackContentHeight =
    _playbackTopPad + _wavyHeight + _timeGap + _timeHeight + _sectionGap + _seedHeight + _playbackBottomPad;
const double _durationMs = 210000.0; // 3:30
const double _videoCorner = 28.0;

/// A looping video, cropped into the screen above the controls' room, with
/// the glass media controls centered on it and glass back and overflow
/// buttons along its top. Below it sits a wavy seek bar with its times and
/// the theme's seed swatches. The video is simulated with a slowly panning
/// and zooming still frame.
class MediaPlayerScene extends StatefulWidget {
  const MediaPlayerScene({super.key});

  @override
  State<MediaPlayerScene> createState() => _MediaPlayerSceneState();
}

class _MediaPlayerSceneState extends State<MediaPlayerScene> with SingleTickerProviderStateMixin {
  final GlobalKey<GlassScopeState> _scopeKey = GlobalKey<GlassScopeState>();
  final ValueNotifier<double> _position = ValueNotifier<double>(0.0);

  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _positionMs = 0.0;
  bool _playing = true;
  bool _scrubbing = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _lastElapsed = Duration.zero;
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _position.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final Duration delta = elapsed - _lastElapsed;
    _lastElapsed = elapsed;
    if (!_playing || _scrubbing) return;
    double next = _positionMs + delta.inMicroseconds / 1000.0;
    if (next >= _durationMs) {
      next = _durationMs;
      _positionMs = next;
      _position.value = next;
      _playing = false;
      _ticker.stop();
      if (mounted) setState(() {});
      return;
    }
    _positionMs = next;
    _position.value = next;
  }

  void _setPlaying(bool value) {
    if (value && _positionMs >= _durationMs) {
      _positionMs = 0.0;
      _position.value = 0.0;
    }
    _playing = value;
    if (value) {
      if (!_ticker.isActive) {
        _lastElapsed = Duration.zero;
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
    if (mounted) setState(() {});
    _scopeKey.currentState?.refreshBackdrop();
  }

  void _seekTo(double ms) {
    final double clamped = ms.clamp(0.0, _durationMs);
    _positionMs = clamped;
    _position.value = clamped;
    if (clamped >= _durationMs && _playing) {
      _setPlaying(false);
    } else if (!_playing) {
      _scopeKey.currentState?.captureBackdrop();
    }
  }

  void _replay() {
    _seekTo(0.0);
    if (!_playing) _setPlaying(true);
  }

  void _forward() {
    _seekTo(_positionMs + 10000.0);
  }

  void _onScrubStart() {
    _scrubbing = true;
  }

  void _onScrubChanged(double fraction) {
    final double ms = fraction * _durationMs;
    _positionMs = ms;
    _position.value = ms;
    if (!_playing) _scopeKey.currentState?.captureBackdrop();
  }

  void _onScrubEnd(double fraction) {
    _scrubbing = false;
    final double ms = fraction * _durationMs;
    _positionMs = ms;
    _position.value = ms;
    if (ms >= _durationMs && _playing) {
      _setPlaying(false);
    } else if (!_playing) {
      _scopeKey.currentState?.refreshBackdrop();
    } else {
      _scopeKey.currentState?.captureBackdrop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeSettings settings = ThemeSettingsScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double topInset = padding.top;
    final double bottomInset = padding.bottom;
    final double bottomHeight = _playbackContentHeight + bottomInset;
    final GlassAppearance mediaAppearance = GlassMediaControlsDefaults.appearance.copyWith(blurRadius: 1.0);
    final GlassAppearance barAppearance = GlassSplitButtonDefaults.appearance(GlassButtonSize.small)
        .copyWith(blurRadius: 1.0);

    return Material(
      color: scheme.surface,
      child: GlassScope(
        key: _scopeKey,
        refreshInterval: _playing ? const Duration(milliseconds: 300) : null,
        background: Column(
        children: <Widget>[
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadiusDirectional.vertical(bottom: Radius.circular(_videoCorner)),
              child: ColoredBox(
                color: Colors.black,
                child: _SimulatedVideo(position: _position, asset: kAlbumPetunia),
              ),
            ),
          ),
          SizedBox(
            height: bottomHeight,
            child: _PlaybackSection(
              position: _position,
              durationMs: _durationMs,
              playing: _playing,
              bottomInset: bottomInset,
              onScrubStart: _onScrubStart,
              onScrubChanged: _onScrubChanged,
              onScrubEnd: _onScrubEnd,
              seed: settings.seed,
              onSeedChange: settings.setSeed,
            ),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Center(
                  child: GlassMediaControls(
                    playing: _playing,
                    onPlayingChange: _setPlaying,
                    onReplay: _replay,
                    onForward: _forward,
                    appearance: mediaAppearance,
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: topInset + 8,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      GlassIconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        size: GlassButtonSize.small,
                        width: GlassIconButtonWidth.wide,
                        appearance: barAppearance,
                        semanticLabel: 'Back',
                        child: const Icon(Icons.arrow_back_rounded),
                      ),
                      GlassIconButton(
                        onPressed: () => settings.setDark(!settings.dark),
                        size: GlassButtonSize.small,
                        width: GlassIconButtonWidth.wide,
                        appearance: barAppearance,
                        semanticLabel: settings.dark ? 'Switch to light theme' : 'Switch to dark theme',
                        child: const Icon(Icons.more_vert_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: bottomHeight),
        ],
        ),
      ),
    );
  }
}

/// The simulated looping video: a still photo that slowly zooms and pans with
/// playback position, clipped to its box.
class _SimulatedVideo extends StatelessWidget {
  const _SimulatedVideo({required this.position, required this.asset});

  final ValueListenable<double> position;
  final String asset;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: position,
      builder: (BuildContext context, double pos, Widget? _) {
        final double t = (pos / _durationMs).clamp(0.0, 1.0);
        final double angle = t * math.pi * 4.0;
        final double scale = 1.14 + 0.07 * math.sin(angle);
        final double dx = 14.0 * math.sin(angle * 0.5 + 0.7);
        final double dy = 10.0 * math.cos(angle * 0.5);
        return ClipRect(
          child: Transform.translate(
            offset: Offset(dx, dy),
            child: Transform.scale(
              scale: scale,
              child: AssetPhoto(asset),
            ),
          ),
        );
      },
    );
  }
}

class _PlaybackSection extends StatelessWidget {
  const _PlaybackSection({
    required this.position,
    required this.durationMs,
    required this.playing,
    required this.bottomInset,
    required this.onScrubStart,
    required this.onScrubChanged,
    required this.onScrubEnd,
    required this.seed,
    required this.onSeedChange,
  });

  final ValueListenable<double> position;
  final double durationMs;
  final bool playing;
  final double bottomInset;
  final VoidCallback onScrubStart;
  final ValueChanged<double> onScrubChanged;
  final ValueChanged<double> onScrubEnd;
  final Color seed;
  final ValueChanged<Color> onSeedChange;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(_screenMargin, _playbackTopPad, _screenMargin, _playbackBottomPad + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _PlaybackProgress(
              position: position,
              durationMs: durationMs,
              playing: playing,
              onScrubStart: onScrubStart,
              onScrubChanged: onScrubChanged,
              onScrubEnd: onScrubEnd,
            ),
            const SizedBox(height: _sectionGap),
            SizedBox(
              height: _seedHeight,
              child: Align(
                alignment: Alignment.centerLeft,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SeedSelector(
                    seed: seed,
                    onSeedChange: onSeedChange,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaybackProgress extends StatefulWidget {
  const _PlaybackProgress({
    required this.position,
    required this.durationMs,
    required this.playing,
    required this.onScrubStart,
    required this.onScrubChanged,
    required this.onScrubEnd,
  });

  final ValueListenable<double> position;
  final double durationMs;
  final bool playing;
  final VoidCallback onScrubStart;
  final ValueChanged<double> onScrubChanged;
  final ValueChanged<double> onScrubEnd;

  @override
  State<_PlaybackProgress> createState() => _PlaybackProgressState();
}

class _PlaybackProgressState extends State<_PlaybackProgress> {
  bool _scrubbing = false;
  double? _scrubFraction;

  double _fractionFromPosition(double pos) => (pos / widget.durationMs).clamp(0.0, 1.0);

  void _handleStart() {
    final double current = _fractionFromPosition(widget.position.value);
    setState(() {
      _scrubbing = true;
      _scrubFraction = current;
    });
    widget.onScrubStart();
  }

  void _handleChanged(double fraction) {
    setState(() => _scrubFraction = fraction);
    widget.onScrubChanged(fraction);
  }

  void _handleEnd() {
    final double fraction = _scrubFraction ?? _fractionFromPosition(widget.position.value);
    setState(() {
      _scrubbing = false;
      _scrubFraction = null;
    });
    widget.onScrubEnd(fraction);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextStyle? style = Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant);
    return ValueListenableBuilder<double>(
      valueListenable: widget.position,
      builder: (BuildContext context, double pos, Widget? _) {
        final double fraction = _scrubbing
            ? (_scrubFraction ?? _fractionFromPosition(pos))
            : _fractionFromPosition(pos);
        final bool wavy = widget.playing && !_scrubbing;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              height: _wavyHeight,
              child: _WavySeekBar(
                fraction: fraction,
                wavy: wavy,
                onScrubStart: _handleStart,
                onScrubChanged: _handleChanged,
                onScrubEnd: _handleEnd,
              ),
            ),
            const SizedBox(height: _timeGap),
            SizedBox(
              height: _timeHeight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(formatTime(fraction * widget.durationMs), style: style),
                  Text('-${formatTime(widget.durationMs - fraction * widget.durationMs)}', style: style),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// M3's slider with Expressive's bar handle and a wavy track. The wave
/// flattens while paused or scrubbing.
class _WavySeekBar extends StatefulWidget {
  const _WavySeekBar({
    required this.fraction,
    required this.wavy,
    required this.onScrubStart,
    required this.onScrubChanged,
    required this.onScrubEnd,
  });

  final double fraction;
  final bool wavy;
  final VoidCallback onScrubStart;
  final ValueChanged<double> onScrubChanged;
  final VoidCallback onScrubEnd;

  @override
  State<_WavySeekBar> createState() => _WavySeekBarState();
}

class _WavySeekBarState extends State<_WavySeekBar> with TickerProviderStateMixin {
  static const double _sidePad = 4.0;

  late final AnimationController _wave;
  late final AnimationController _amplitude;
  int? _pointer;

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _amplitude = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
    if (widget.wavy) {
      _amplitude.value = 1.0;
      _wave.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _WavySeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.wavy != oldWidget.wavy) {
      if (widget.wavy) {
        _wave.repeat();
        _amplitude.animateTo(1.0, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      } else {
        _wave.stop();
        _amplitude.animateTo(0.0, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    _amplitude.dispose();
    super.dispose();
  }

  void _report(double localDx) {
    final double width = context.size?.width ?? 0.0;
    if (width <= _sidePad * 2.0) return;
    final double fraction = ((localDx - _sidePad) / (width - _sidePad * 2.0)).clamp(0.0, 1.0);
    widget.onScrubChanged(fraction);
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    widget.onScrubStart();
    _report(event.localPosition.dx);
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _report(event.localPosition.dx);
  }

  void _end(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    widget.onScrubEnd();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: _end,
            onPointerCancel: _end,
            child: AnimatedBuilder(
              animation: Listenable.merge(<Listenable>[_wave, _amplitude]),
              builder: (BuildContext context, Widget? _) {
                return CustomPaint(
                  size: Size(constraints.maxWidth, _wavyHeight),
                  painter: _WavyBarPainter(
                    fraction: widget.fraction.clamp(0.0, 1.0),
                    phase: _wave.value,
                    amplitude: _amplitude.value,
                    activeColor: scheme.primary,
                    trackColor: scheme.secondaryContainer,
                    thumbColor: scheme.primary,
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _WavyBarPainter extends CustomPainter {
  const _WavyBarPainter({
    required this.fraction,
    required this.phase,
    required this.amplitude,
    required this.activeColor,
    required this.trackColor,
    required this.thumbColor,
  });

  final double fraction;
  final double phase;
  final double amplitude;
  final Color activeColor;
  final Color trackColor;
  final Color thumbColor;

  static const double _sidePad = 4.0;
  static const double _halfGap = 8.0; // thumb half-width + gap
  static const double _wavelength = 22.0;
  static const double _waveAmplitude = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= _sidePad * 2.0) return;
    final double centerY = size.height / 2.0;
    final double trackLength = size.width - _sidePad * 2.0;
    final double thumbX = _sidePad + fraction * trackLength;

    final Paint trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    _drawWave(
      canvas,
      (thumbX + _halfGap).clamp(_sidePad, size.width - _sidePad),
      size.width - _sidePad,
      centerY,
      trackPaint,
    );
    _drawWave(
      canvas,
      _sidePad,
      (thumbX - _halfGap).clamp(_sidePad, size.width - _sidePad),
      centerY,
      activePaint,
    );

    final RRect thumb = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(thumbX, centerY), width: 4.0, height: 44.0),
      const Radius.circular(2.0),
    );
    canvas.drawRRect(thumb, Paint()..color = thumbColor);
  }

  void _drawWave(Canvas canvas, double start, double end, double centerY, Paint paint) {
    if (end - start <= 0.5) return;
    final Path path = Path();
    final double amp = _waveAmplitude * amplitude.clamp(0.0, 1.0);
    if (amp <= 0.05) {
      path.moveTo(start, centerY);
      path.lineTo(end, centerY);
      canvas.drawPath(path, paint);
      return;
    }
    const double step = 2.0;
    double x = start;
    path.moveTo(x, centerY + amp * math.sin((x / _wavelength) * 2.0 * math.pi + phase * 2.0 * math.pi));
    while (x < end) {
      x = math.min(end, x + step);
      path.lineTo(x, centerY + amp * math.sin((x / _wavelength) * 2.0 * math.pi + phase * 2.0 * math.pi));
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WavyBarPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.phase != phase ||
        oldDelegate.amplitude != amplitude ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.thumbColor != thumbColor;
  }
}
