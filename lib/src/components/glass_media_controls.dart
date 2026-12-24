import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../glass_scope.dart';
import '../glass_types.dart';
import '../motion.dart';
import '../press.dart';
import 'component_utils.dart';

/// Container and icon colors for [GlassMediaControls].
@immutable
class GlassMediaControlsColors {
  const GlassMediaControlsColors({
    required this.sideContainerColor,
    required this.sideContentColor,
    required this.pausedContainerColor,
    required this.pausedContentColor,
    required this.playingContainerColor,
    required this.playingContentColor,
  });

  final Color sideContainerColor;
  final Color sideContentColor;
  final Color pausedContainerColor;
  final Color pausedContentColor;
  final Color playingContainerColor;
  final Color playingContentColor;
}

/// Defaults for [GlassMediaControls].
abstract final class GlassMediaControlsDefaults {
  static const double height = 96.0;
  static const double sideWidth = 64.0;
  static const double playWidth = 128.0;
  static const double spacing = 8.0;
  static const double pausedCorner = height / 2.0;
  static const double playingCorner = 24.0;
  static const double sideCorner = height / 2.0;
  static const double sideIconSize = 32.0;
  static const double playIconSize = 40.0;
  static const double shoveStiffness = 60.0;
  static const double shoveDamping = 0.45;
  static const double travelMergeRadius = 60.0;
  static const double shrinkDelay = 0.35;
  static const double iconFadeEnd = 0.2;
  static const double tintAlpha = 0.75;

  /// Glass sized for the 96dp controls.
  static GlassAppearance appearance = const GlassAppearance().sizedFor(height);

  static GlassMediaControlsColors colors(
    ColorScheme scheme, {
    Color? sideContainerColor,
    Color? sideContentColor,
    Color? pausedContainerColor,
    Color? pausedContentColor,
    Color? playingContainerColor,
    Color? playingContentColor,
  }) {
    return GlassMediaControlsColors(
      sideContainerColor: sideContainerColor ?? scheme.primaryContainer,
      sideContentColor: sideContentColor ?? scheme.onPrimaryContainer,
      pausedContainerColor: pausedContainerColor ?? scheme.primaryContainer,
      pausedContentColor: pausedContentColor ?? scheme.onPrimaryContainer,
      playingContainerColor: playingContainerColor ?? scheme.primary,
      playingContentColor: playingContentColor ?? scheme.onPrimary,
    );
  }
}

/// Glass media controls: a large play/pause button between replay-10 and
/// forward-10, all in one [GlassGroup] so they blob together while traveling.
///
/// Paused, only the play pill shows, with the side buttons tucked behind it.
/// Playing tints it and shoots the side buttons out; pausing slides them back
/// in, where they merge and shrink away. Presses trade space between the
/// buttons: the pressed one grows while its neighbors give way.
class GlassMediaControls extends StatefulWidget {
  const GlassMediaControls({
    super.key,
    required this.playing,
    required this.onPlayingChange,
    this.onReplay,
    this.onForward,
    this.colors,
    this.appearance,
    this.travelMergeRadius = GlassMediaControlsDefaults.travelMergeRadius,
    this.tintAlpha = GlassMediaControlsDefaults.tintAlpha,
    this.expansionStiffness = 140.0,
  });

  final bool playing;
  final ValueChanged<bool> onPlayingChange;
  final VoidCallback? onReplay;
  final VoidCallback? onForward;

  /// Defaults to [GlassMediaControlsDefaults.colors].
  final GlassMediaControlsColors? colors;
  final GlassAppearance? appearance;
  final double travelMergeRadius;
  final double tintAlpha;
  final double expansionStiffness;

  @override
  State<GlassMediaControls> createState() => _GlassMediaControlsState();
}

class _GlassMediaControlsState extends State<GlassMediaControls> with TickerProviderStateMixin {
  final GlassGroup _group = GlassGroup(mergeRadius: 0.0);
  late final SpringValue _expansion = SpringValue(this, initial: widget.playing ? 1.0 : 0.0);
  late final PressSprings _replay = _makePress();
  late final PressSprings _play = _makePress();
  late final PressSprings _forward = _makePress();
  late final Listenable _animation = Listenable.merge(<Listenable>[_expansion, _replay, _play, _forward]);

  PressSprings _makePress() {
    return PressSprings(
      this,
      pressStiffness: 320.0,
      pressDampingRatio: 0.8,
      shoveStiffness: GlassMediaControlsDefaults.shoveStiffness,
      shoveDampingRatio: GlassMediaControlsDefaults.shoveDamping,
      squishStiffness: 800.0,
      squishDampingRatio: 0.85,
    );
  }

  @override
  void didUpdateWidget(covariant GlassMediaControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing != widget.playing) {
      _expansion.animateTo(
        widget.playing ? 1.0 : 0.0,
        stiffness: widget.expansionStiffness,
        dampingRatio: widget.playing ? 0.55 : 1.0,
      );
    }
  }

  @override
  void dispose() {
    _expansion.dispose();
    _replay.dispose();
    _play.dispose();
    _forward.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final GlassMediaControlsColors colors = widget.colors ?? GlassMediaControlsDefaults.colors(scheme);
    final GlassAppearance appearance = widget.appearance ?? GlassMediaControlsDefaults.appearance;

    return AnimatedBuilder(
      animation: _animation,
      builder: (BuildContext context, Widget? _) {
        final double e = _expansion.value;
        final double collapse = 1.0 - e;
        final double shrink = ((collapse - GlassMediaControlsDefaults.shrinkDelay) / (1.0 - GlassMediaControlsDefaults.shrinkDelay)).clamp(0.0, 1.0);
        final double sideIconAlpha = (1.0 - collapse / GlassMediaControlsDefaults.iconFadeEnd).clamp(0.0, 1.0);
        final double travel = (4.0 * e * collapse).clamp(0.0, 1.0);
        _group.mergeRadius = widget.travelMergeRadius * travel;

        final double cc = e.clamp(0.0, 1.0);
        final Color playTint = Color.lerp(colors.pausedContainerColor, colors.playingContainerColor, cc)!;
        final Color playIconColor = Color.lerp(colors.pausedContentColor, colors.playingContentColor, cc)!;

        const double side = GlassMediaControlsDefaults.sideWidth;
        const double playBase = GlassMediaControlsDefaults.playWidth;
        const double spacing = GlassMediaControlsDefaults.spacing;
        const double height = GlassMediaControlsDefaults.height;
        const double pressedCorner = 20.0; // PressShape.corner(96)
        final double sideGrowth = PressShape.growth(side);
        final double playGrowth = PressShape.growth(playBase);

        final double r = math.max(0.0, _replay.press.value);
        final double p = math.max(0.0, _play.press.value);
        final double f = math.max(0.0, _forward.press.value);
        final double rs = _replay.shove.value;
        final double ps = _play.shove.value;
        final double fs = _forward.shove.value;

        final double replayW = side + r * sideGrowth - ps * playGrowth / 2.0;
        final double forwardW = side + f * sideGrowth - ps * playGrowth / 2.0;
        final double playW = math.max(0.0, playBase + p * playGrowth - (rs + fs) * sideGrowth);
        final double leftGap = spacing - ((r - rs) * sideGrowth + (p - ps) * playGrowth / 2.0);
        final double rightGap = spacing - ((f - fs) * sideGrowth + (p - ps) * playGrowth / 2.0);

        final double replayH = math.max(1.0, height * PressShape.scale(r));
        final double playH = math.max(1.0, height * PressShape.scale(p));
        final double forwardH = math.max(1.0, height * PressShape.scale(f));
        final double replayTop = (height - replayH) / 2.0;
        final double playTop = (height - playH) / 2.0;
        final double forwardTop = (height - forwardH) / 2.0;

        final double playX = e * (replayW + leftGap);
        final double forwardX = playX + playW - forwardW + e * (forwardW + rightGap);
        final double totalW = math.max(playX + playW, forwardX + forwardW);

        final double replaySquish = _replay.squish.value.clamp(0.0, 1.2);
        final double playSquish = _play.squish.value.clamp(0.0, 1.2);
        final double forwardSquish = _forward.squish.value.clamp(0.0, 1.2);

        final bool sideEnabled = widget.playing && collapse < 0.5;

        Widget sideButton({
          required PressSprings springs,
          required double width,
          required double btnHeight,
          required double squish,
          required Widget icon,
          required VoidCallback? onTap,
          required String label,
        }) {
          final GlassCorners corners = GlassCorners.all(GlassMediaControlsDefaults.sideCorner)
              .lerpTo(GlassCorners.all(pressedCorner), squish);
          return GlassPressable(
            onTap: sideEnabled ? onTap : null,
            enabled: sideEnabled,
            onPressedChanged: springs.setPressed,
            semanticLabel: label,
            excludeChildSemantics: true,
            child: GlassElement(
              corners: corners,
              tint: colors.sideContainerColor.withTint(widget.tintAlpha),
              group: _group,
              scale: math.max(0.0, 1.0 - shrink),
              appearance: appearance,
              child: Opacity(
                opacity: sideIconAlpha,
                child: Center(
                  child: IconTheme(
                    data: IconThemeData(color: colors.sideContentColor, size: GlassMediaControlsDefaults.sideIconSize),
                    child: SizedBox.square(
                      dimension: GlassMediaControlsDefaults.sideIconSize,
                      child: Center(child: icon),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final Widget replayChild = sideButton(
          springs: _replay,
          width: replayW,
          btnHeight: replayH,
          squish: replaySquish,
          icon: const Icon(Icons.replay_10),
          onTap: widget.onReplay,
          label: 'Replay 10 seconds',
        );
        final Widget forwardChild = sideButton(
          springs: _forward,
          width: forwardW,
          btnHeight: forwardH,
          squish: forwardSquish,
          icon: const Icon(Icons.forward_10),
          onTap: widget.onForward,
          label: 'Forward 10 seconds',
        );

        final double playRestCorner = glassLerp(
          GlassMediaControlsDefaults.pausedCorner,
          GlassMediaControlsDefaults.playingCorner,
          cc,
        );
        final GlassCorners playCorners = GlassCorners.all(playRestCorner)
            .lerpTo(GlassCorners.all(pressedCorner), playSquish);

        final Widget playChild = GlassPressable(
          onTap: () => widget.onPlayingChange(!widget.playing),
          onPressedChanged: _play.setPressed,
          semanticLabel: widget.playing ? 'Pause' : 'Play',
          excludeChildSemantics: true,
          child: GlassElement(
            corners: playCorners,
            tint: playTint.withTint(widget.tintAlpha),
            group: _group,
            appearance: appearance,
            child: Center(
              child: IconTheme(
                data: IconThemeData(color: playIconColor, size: GlassMediaControlsDefaults.playIconSize),
                child: SizedBox.square(
                  dimension: GlassMediaControlsDefaults.playIconSize,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Opacity(
                        opacity: (1.0 - cc).clamp(0.0, 1.0),
                        child: const Icon(Icons.play_arrow),
                      ),
                      Opacity(
                        opacity: cc.clamp(0.0, 1.0),
                        child: const Icon(Icons.pause),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        return SizedBox(
          width: totalW,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                left: 0.0,
                top: replayTop,
                width: math.max(0.0, replayW),
                height: replayH,
                child: replayChild,
              ),
              Positioned(
                left: forwardX,
                top: forwardTop,
                width: math.max(0.0, forwardW),
                height: forwardH,
                child: forwardChild,
              ),
              Positioned(
                left: playX,
                top: playTop,
                width: math.max(0.0, playW),
                height: playH,
                child: playChild,
              ),
            ],
          ),
        );
      },
    );
  }
}
