import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Theme;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'glass_types.dart';

/// Asset key of the bundled glass fragment shader when the library is used as
/// a package dependency. Shaders in a package are bundled under its package
/// prefix.
const String kGlassShaderAsset = 'packages/materialglass/shaders/glass.frag';

/// Keys tried when loading the shader, most specific first. When tests run
/// inside this package the bare key resolves instead of the package-prefixed
/// one.
const List<String> _shaderAssetCandidates = <String>[
  kGlassShaderAsset,
  'shaders/glass.frag',
];

/// Upper bound on shapes merged into one glass surface (one batch).
const int kMaxGlassShapes = 8;

/// Allows an ancestor to ask a [GlassScope] to re-capture its backdrop, for
/// example after an image in the background finished loading.
class GlassScopeController {
  VoidCallback? _refresh;

  /// Requests a fresh backdrop capture.
  void refresh() => _refresh?.call();
}

/// Hosts glass: paints [background] and captures it as the backdrop, then
/// paints every [GlassElement] declared in [child] above it, refracting that
/// backdrop. Glass elements and their content float above the background.
///
/// Works on Android, Linux, macOS, Windows, iOS and the web: the shader is a
/// regular Flutter [ui.FragmentProgram] and the backdrop is captured with
/// [RenderRepaintBoundary.toImage].
///
/// Put the moving or scrolling content in [background] and the fixed glass
/// controls (toolbars, FABs, buttons, menus) in [child].
class GlassScope extends StatefulWidget {
  const GlassScope({
    super.key,
    required this.background,
    required this.child,
    this.underlay,
    this.appearance = const GlassAppearance(),
    this.refreshInterval,
    this.capturePixelRatio,
    this.controller,
  });

  /// The content the glass refracts. It should fill the scope.
  final Widget background;

  /// Optional content painted above [background] but below the glass overlay
  /// and [child], such as a dimming scrim or a lifted image. It is not part
  /// of the captured backdrop, so it can animate without a capture cost.
  final Widget? underlay;

  /// The foreground, containing [GlassElement]s and any other content that
  /// should draw above the glass.
  final Widget child;

  /// The look of any glass that does not set its own [GlassAppearance].
  final GlassAppearance appearance;

  /// If set, the backdrop is re-captured on this interval. Useful when
  /// [background] animates continuously (for example a looping video).
  final Duration? refreshInterval;

  /// Pixel ratio used when capturing the backdrop. Defaults to the device
  /// pixel ratio, capped at 2.0 (and at 2400 physical pixels on the long side).
  final double? capturePixelRatio;

  /// Optional controller for forcing backdrop refreshes.
  final GlassScopeController? controller;

  /// The nearest [GlassScopeState] above [context].
  static GlassScopeState of(BuildContext context) {
    final GlassScopeState? state = maybeOf(context);
    assert(state != null, 'No GlassScope found in the widget tree.');
    return state!;
  }

  /// The nearest [GlassScopeState] above [context], if any.
  static GlassScopeState? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_GlassScopeInherited>()?.state;
  }

  @override
  State<GlassScope> createState() => GlassScopeState();
}

class _GlassScopeInherited extends InheritedWidget {
  const _GlassScopeInherited({required this.state, required super.child});

  final GlassScopeState state;

  @override
  bool updateShouldNotify(_GlassScopeInherited oldWidget) => !identical(state, oldWidget.state);
}

class _RepaintNotifier extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// State of a [GlassScope]. Public so glass components can ask for repaints
/// while they animate.
class GlassScopeState extends State<GlassScope> {
  final GlobalKey _backgroundKey = GlobalKey();
  final GlobalKey _stackKey = GlobalKey();
  final _RepaintNotifier _repaint = _RepaintNotifier();
  final List<GlassElementState> _elements = <GlassElementState>[];
  final Map<Object, ui.FragmentShader> _shaders = <Object, ui.FragmentShader>{};

  ui.FragmentProgram? _program;
  ui.Image? _backdrop;
  bool _capturing = false;
  bool _captureAgain = false;
  bool _didInitialCapture = false;
  Timer? _captureTimer;
  Timer? _periodicTimer;
  Size? _lastSize;
  late final _GlassPainter _painter = _GlassPainter(this);

  /// Registered glass elements, in attach order (which is also paint order).
  Iterable<GlassElementState> get elements => _elements;

  /// The latest captured backdrop image, or null before the first capture.
  ui.Image? get backdrop => _backdrop;

  /// The render box of the scope's stack, in whose coordinates all shapes live.
  RenderBox? get scopeRenderBox {
    final RenderObject? object = _stackKey.currentContext?.findRenderObject();
    return object is RenderBox && object.attached && object.hasSize ? object : null;
  }

  /// The loaded fragment program, if the shader asset has loaded.
  ui.FragmentProgram? get shaderProgram => _program;

  /// The current [GlassAppearance] assigned to the scope.
  GlassAppearance get appearance => widget.appearance;

  /// Whether the renderer is currently using the real shader + backdrop path.
  bool get isShaderReady => _program != null && _backdrop != null;

  @override
  void initState() {
    super.initState();
    widget.controller?._refresh = _handleExternalRefresh;
    _loadShader();
    _syncPeriodic();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The backdrop usually depends on these; re-capture when they change.
    Theme.of(context);
    MediaQuery.maybeOf(context);
    Directionality.of(context);
    if (!_didInitialCapture) {
      _didInitialCapture = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _captureSoon();
      });
    } else {
      // Device pixel ratio, locale or theme changed: capture again.
      _captureSoon();
    }
  }

  @override
  void didUpdateWidget(covariant GlassScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      if (oldWidget.controller?._refresh == _handleExternalRefresh) {
        oldWidget.controller?._refresh = null;
      }
      widget.controller?._refresh = _handleExternalRefresh;
    }
    if (oldWidget.refreshInterval != widget.refreshInterval) {
      _syncPeriodic();
    }
    if (!identical(oldWidget.background, widget.background) ||
        oldWidget.appearance != widget.appearance ||
        oldWidget.capturePixelRatio != widget.capturePixelRatio) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _ping();
        _captureSoon();
      });
    }
  }

  @override
  void dispose() {
    if (widget.controller?._refresh == _handleExternalRefresh) {
      widget.controller?._refresh = null;
    }
    _captureTimer?.cancel();
    _periodicTimer?.cancel();
    for (final ui.FragmentShader shader in _shaders.values) {
      shader.dispose();
    }
    _shaders.clear();
    _backdrop?.dispose();
    _backdrop = null;
    _repaint.dispose();
    super.dispose();
  }

  void _handleExternalRefresh() {
    _captureSoon();
  }

  /// Requests a fresh backdrop capture (for example when an image in the
  /// background finishes loading or a background animation settles).
  void refreshBackdrop() => _captureSoon();

  /// Requests a backdrop capture as soon as possible, without the trailing
  /// retries of [refreshBackdrop]. Cheap to call in a throttled animation
  /// callback (for example while a zoom spring moves the background).
  void captureBackdrop() => _scheduleCapture();

  void _syncPeriodic() {
    _periodicTimer?.cancel();
    final Duration? interval = widget.refreshInterval;
    if (interval != null && interval > Duration.zero) {
      _periodicTimer = Timer.periodic(interval, (_) => _scheduleCapture());
    }
  }

  Future<void> _loadShader() async {
    for (final String asset in _shaderAssetCandidates) {
      try {
        final ui.FragmentProgram program = await ui.FragmentProgram.fromAsset(asset);
        if (!mounted) return;
        _program = program;
        _ping();
        return;
      } catch (_) {
        // Try the next candidate. Keep working with the lightweight fallback
        // renderer when shaders are unavailable (for example in a
        // stripped-down test environment).
      }
    }
    debugPrint('MaterialGlass: shader unavailable, using fallback glass.');
  }

  void _captureSoon() {
    _scheduleCapture();
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (mounted) _scheduleCapture();
    });
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (mounted) _scheduleCapture();
    });
  }

  void _scheduleCapture({Duration delay = Duration.zero}) {
    if (!mounted) return;
    if (_captureTimer != null) return;
    _captureTimer = Timer(delay, () {
      _captureTimer = null;
      unawaited(_capture());
    });
  }

  Future<void> _capture() async {
    if (_capturing) {
      _captureAgain = true;
      return;
    }
    if (!mounted) return;
    final RenderObject? object = _backgroundKey.currentContext?.findRenderObject();
    if (object is! RenderRepaintBoundary || !object.hasSize || object.size.isEmpty) {
      return;
    }
    // The boundary is still waiting for the paint that will settle its new
    // look (theme change, layout, image load). Capture right after that frame
    // instead of asking for an image of a dirty layer.
    if (object.debugNeedsPaint) {
      _scheduleCapture(delay: const Duration(milliseconds: 32));
      return;
    }
    final double dpr = widget.capturePixelRatio ?? math.min(MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0, 2.0);
    double ratio = dpr <= 0 ? 1.0 : dpr;
    final double longSide = math.max(object.size.width, object.size.height) * ratio;
    const double maxSide = 2400.0;
    if (longSide > maxSide) {
      ratio *= maxSide / longSide;
    }
    _capturing = true;
    try {
      final ui.Image image = await object.toImage(pixelRatio: ratio);
      if (!mounted) {
        image.dispose();
        return;
      }
      final ui.Image? old = _backdrop;
      _backdrop = image;
      old?.dispose();
      _ping();
    } catch (error) {
      debugPrint('MaterialGlass: backdrop capture failed: $error');
    } finally {
      _capturing = false;
    }
    if (_captureAgain && mounted) {
      _captureAgain = false;
      _scheduleCapture();
    }
  }

  /// Registers a [GlassElement]. Called automatically by [GlassElement].
  void registerElement(GlassElementState element) {
    if (!_elements.contains(element)) {
      _elements.add(element);
      _ping();
    }
  }

  /// Unregisters a [GlassElement]. Called automatically by [GlassElement].
  void unregisterElement(GlassElementState element) {
    if (_elements.remove(element)) {
      _ping();
    }
  }

  /// Requests a repaint of the glass overlay. Components call this while
  /// animating their shape (merge radius, scale, tint...).
  void markNeedsGlassPaint() {
    _ping();
  }

  void _ping() {
    if (!mounted) return;
    _repaint.ping();
  }

  /// Ensures a fragment shader instance for [key], one per batch.
  ui.FragmentShader? shaderFor(Object key) {
    final ui.FragmentProgram? program = _program;
    if (program == null) return null;
    return _shaders.putIfAbsent(key, program.fragmentShader);
  }

  /// Disposes shaders for batches that no longer exist.
  void retainShaders(Set<Object> liveKeys) {
    if (_shaders.length <= liveKeys.length) return;
    final List<Object> stale = _shaders.keys.where((Object key) => !liveKeys.contains(key)).toList();
    for (final Object key in stale) {
      _shaders.remove(key)?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return _GlassScopeInherited(
      state: this,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Size size = constraints.biggest;
          if (size != _lastSize) {
            _lastSize = size;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _ping();
              _scheduleCapture();
            });
          }
          return Stack(
            key: _stackKey,
            fit: StackFit.expand,
            children: <Widget>[
              NotificationListener<ScrollNotification>(
                onNotification: (ScrollNotification notification) {
                  _scheduleCapture(delay: const Duration(milliseconds: 70));
                  return false;
                },
                child: RepaintBoundary(key: _backgroundKey, child: widget.background),
              ),
              if (widget.underlay != null) widget.underlay!,
              IgnorePointer(
                child: CustomPaint(painter: _painter, child: const SizedBox.expand()),
              ),
              widget.child,
            ],
          );
        },
      ),
    );
  }
}

/// One glass element: paints a tinted, refracting rounded rect behind [child]
/// in the nearest [GlassScope]'s overlay.
///
/// The element's [child] determines its size and layout. [corners] are in
/// logical pixels; [tint]'s alpha is the tint strength (0 = clear glass).
///
/// Elements sharing a [group] render as one smooth-union surface and blob
/// together within the group's merge radius (at most [kMaxGlassShapes] per
/// batch; extras draw on their own).
class GlassElement extends StatefulWidget {
  const GlassElement({
    super.key,
    required this.corners,
    this.tint = const Color(0x00000000),
    this.group,
    this.scale = 1.0,
    this.appearance,
    this.mergeRadius = 0.0,
    required this.child,
  });

  /// Per-corner radii of the rounded rect.
  final GlassCorners corners;

  /// Color mixed into the refracted backdrop; alpha is the tint strength.
  final Color tint;

  /// Optional merge group.
  final GlassGroup? group;

  /// Scales the glass shape about its center, independent of layout.
  final double scale;

  /// Overrides the scope's appearance for this glass.
  final GlassAppearance? appearance;

  /// How far this shape reaches to blob with the rest of its group.
  final double mergeRadius;

  /// The content drawn on top of the glass.
  final Widget child;

  @override
  State<GlassElement> createState() => GlassElementState();
}

class GlassElementState extends State<GlassElement> {
  final GlobalKey _boxKey = GlobalKey();
  GlassScopeState? _scope;
  TextDirection _textDirection = TextDirection.ltr;

  /// The render box of the element's child, or null if not laid out.
  RenderBox? get renderBox {
    final RenderObject? object = _boxKey.currentContext?.findRenderObject();
    return object is RenderBox && object.attached && object.hasSize ? object : null;
  }

  /// Resolved layout direction at this element.
  TextDirection get textDirection => _textDirection;

  void _attachToScope() {
    final GlassScopeState? scope = GlassScope.maybeOf(context);
    if (!identical(scope, _scope)) {
      _scope?.unregisterElement(this);
      _scope = scope;
      _scope?.registerElement(this);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    _attachToScope();
  }

  @override
  void activate() {
    super.activate();
    _attachToScope();
  }

  @override
  void deactivate() {
    // Unregister while the element is out of the tree: the scope repaints
    // before finalizeTree() disposes removed elements, and their render
    // objects are already inactive at that point. Clear [_scope] so a
    // following activate() re-registers even with the same scope instance.
    final GlassScopeState? scope = _scope;
    _scope = null;
    scope?.unregisterElement(this);
    super.deactivate();
  }

  @override
  void didUpdateWidget(covariant GlassElement oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scope?.markNeedsGlassPaint();
    });
  }

  @override
  void dispose() {
    _scope?.unregisterElement(this);
    _scope = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(key: _boxKey, child: widget.child);
  }
}

// ---------------------------------------------------------------------------
// Painting
// ---------------------------------------------------------------------------

class _GlassMember {
  _GlassMember({
    required this.element,
    required this.center,
    required this.halfSize,
    required this.radii,
    required this.tint,
    required this.mergeRadius,
    required this.effectiveMerge,
  });

  final GlassElementState element;
  final Offset center;
  final Size halfSize;
  final List<double> radii;
  final Color tint;
  final double mergeRadius;
  final double effectiveMerge;

  _GlassMember withEffectiveMerge(double value) {
    return _GlassMember(
      element: element,
      center: center,
      halfSize: halfSize,
      radii: radii,
      tint: tint,
      mergeRadius: mergeRadius,
      effectiveMerge: value,
    );
  }
}

class _GlassBatch {
  _GlassBatch({
    required this.key,
    required this.members,
    required this.appearance,
    required this.clipBounds,
  });

  final Object key;
  final List<_GlassMember> members;
  final GlassAppearance appearance;
  final Rect clipBounds;
}

// Shader uniform float layout. Must match the declaration order in
// shaders/glass.frag.
const int _uScopeSize = 0; // 2 floats
const int _uCount = 2; // 1
const int _uCenters = 3; // 16 (8 * vec2)
const int _uHalfSizes = 19; // 16 (8 * vec2)
const int _uRadii = 35; // 32 (8 * vec4)
const int _uTints = 67; // 32 (8 * vec4)
const int _uMerge = 99; // 8
const int _uExtrusion = 107;
const int _uBevelWidth = 108;
const int _uStrength = 109;
const int _uAberration = 110;
const int _uBlurRadius = 111;
const int _uLightAngle = 112;
const int _uFresnelPower = 113;
const int _uRimSharpness = 114;
const int _uRimStrength = 115;
const int _uRimFloor = 116;
const int _uniformFloatCount = 117;

class _GlassPainter extends CustomPainter {
  _GlassPainter(this.scope) : super(repaint: scope._repaint);

  final GlassScopeState scope;
  final Float32List _uniforms = Float32List(_uniformFloatCount);

  @override
  void paint(Canvas canvas, Size size) {
    final RenderBox? root = scope.scopeRenderBox;
    if (root == null || size.isEmpty) return;
    final List<_GlassBatch> batches = _collectBatches(root);
    if (batches.isEmpty) return;

    final ui.Image? image = scope.backdrop;
    final ui.FragmentProgram? program = scope.shaderProgram;
    if (image == null || program == null) {
      _paintFallback(canvas, batches);
      return;
    }

    final Set<Object> liveKeys = <Object>{};
    for (final _GlassBatch batch in batches) {
      liveKeys.add(batch.key);
      final ui.FragmentShader? shader = scope.shaderFor(batch.key);
      if (shader == null) continue;
      _fillUniforms(size, batch);
      for (int i = 0; i < _uniformFloatCount; i++) {
        shader.setFloat(i, _uniforms[i]);
      }
      shader.setImageSampler(0, image);
      final Paint paint = Paint()
        ..shader = shader
        ..isAntiAlias = true;
      canvas.save();
      canvas.clipRect(batch.clipBounds);
      // Drawn at the scope's origin so FlutterFragCoord().xy is in scope
      // logical coordinates for every batch.
      canvas.drawRect(Offset.zero & size, paint);
      canvas.restore();
    }
    scope.retainShaders(liveKeys);
  }

  List<_GlassBatch> _collectBatches(RenderBox root) {
    final LinkedHashMap<Object, List<_GlassMember>> grouped = LinkedHashMap<Object, List<_GlassMember>>();
    final Map<Object, GlassAppearance> appearances = <Object, GlassAppearance>{};
    final Map<Object, GlassGroup?> groupOf = <Object, GlassGroup?>{};

    for (final GlassElementState element in scope.elements) {
      final RenderBox? box = element.renderBox;
      if (box == null || !box.attached || !box.hasSize) continue;
      final double width = box.size.width;
      final double height = box.size.height;
      if (width <= 0.01 || height <= 0.01) continue;
      final double scale = element.widget.scale;
      if (!scale.isFinite || scale <= 0.0001) continue;

      final Offset topLeft = box.localToGlobal(Offset.zero, ancestor: root);
      final Offset center = Offset(topLeft.dx + width / 2.0, topLeft.dy + height / 2.0);
      final GlassGroup? group = element.widget.group;
      final Object key = group ?? element;
      final double effectiveMerge = math.max(element.widget.mergeRadius, group?.mergeRadius ?? 0.0);
      final _GlassMember member = _GlassMember(
        element: element,
        center: center,
        halfSize: Size(width / 2.0 * scale, height / 2.0 * scale),
        radii: element.widget.corners.resolve(element.textDirection, scale),
        tint: element.widget.tint,
        mergeRadius: element.widget.mergeRadius,
        effectiveMerge: effectiveMerge,
      );
      grouped.putIfAbsent(key, () => <_GlassMember>[]).add(member);
      appearances.putIfAbsent(key, () => element.widget.appearance ?? scope.appearance);
      groupOf.putIfAbsent(key, () => group);
    }

    final List<_GlassBatch> batches = <_GlassBatch>[];
    void addBatch(Object key, List<_GlassMember> members, GlassAppearance appearance) {
      if (members.isEmpty) return;
      Rect bounds = _rectOf(members.first);
      double maxMerge = 0.0;
      for (final _GlassMember member in members) {
        bounds = bounds.expandToInclude(_rectOf(member));
        maxMerge = math.max(maxMerge, member.effectiveMerge);
      }
      batches.add(
        _GlassBatch(
          key: key,
          members: members,
          appearance: appearance,
          clipBounds: bounds.inflate(maxMerge + 4.0),
        ),
      );
    }

    for (final MapEntry<Object, List<_GlassMember>> entry in grouped.entries) {
      final GlassAppearance appearance = appearances[entry.key]!;
      final GlassGroup? group = groupOf[entry.key];
      final List<_GlassMember> members = entry.value;
      if (members.length <= kMaxGlassShapes) {
        addBatch(entry.key, members, appearance);
      } else {
        addBatch(entry.key, members.sublist(0, kMaxGlassShapes), appearance);
        // Members beyond the shader's cap draw on their own, with no group
        // merge floor.
        for (final _GlassMember member in members.sublist(kMaxGlassShapes)) {
          if (group != null && member.mergeRadius < 0) continue;
          addBatch(
            _OverflowBatchKey(member.element),
            <_GlassMember>[member.withEffectiveMerge(member.mergeRadius)],
            member.element.widget.appearance ?? scope.appearance,
          );
        }
      }
    }
    return batches;
  }

  static Rect _rectOf(_GlassMember member) {
    return Rect.fromCenter(
      center: member.center,
      width: member.halfSize.width * 2.0,
      height: member.halfSize.height * 2.0,
    );
  }

  void _fillUniforms(Size size, _GlassBatch batch) {
    _uniforms.fillRange(0, _uniformFloatCount, 0);
    _uniforms[_uScopeSize] = size.width;
    _uniforms[_uScopeSize + 1] = size.height;
    final int count = math.min(batch.members.length, kMaxGlassShapes);
    _uniforms[_uCount] = count.toDouble();
    for (int i = 0; i < count; i++) {
      final _GlassMember m = batch.members[i];
      final int ci = _uCenters + i * 2;
      _uniforms[ci] = m.center.dx;
      _uniforms[ci + 1] = m.center.dy;
      final int hi = _uHalfSizes + i * 2;
      _uniforms[hi] = m.halfSize.width;
      _uniforms[hi + 1] = m.halfSize.height;
      final int ri = _uRadii + i * 4;
      _uniforms[ri] = m.radii[0];
      _uniforms[ri + 1] = m.radii[1];
      _uniforms[ri + 2] = m.radii[2];
      _uniforms[ri + 3] = m.radii[3];
      final int ti = _uTints + i * 4;
      final Color c = m.tint;
      _uniforms[ti] = c.r;
      _uniforms[ti + 1] = c.g;
      _uniforms[ti + 2] = c.b;
      _uniforms[ti + 3] = c.a;
      _uniforms[_uMerge + i] = m.effectiveMerge;
    }
    final GlassAppearance a = batch.appearance;
    _uniforms[_uExtrusion] = a.extrusion;
    _uniforms[_uBevelWidth] = a.bevelWidth;
    _uniforms[_uStrength] = a.strength;
    _uniforms[_uAberration] = a.aberration;
    _uniforms[_uBlurRadius] = a.blurRadius;
    _uniforms[_uLightAngle] = math.pi / 4.0;
    _uniforms[_uFresnelPower] = 1.0;
    _uniforms[_uRimSharpness] = 4.0;
    _uniforms[_uRimStrength] = 1.0;
    _uniforms[_uRimFloor] = 0.15;
  }

  void _paintFallback(Canvas canvas, List<_GlassBatch> batches) {
    for (final _GlassBatch batch in batches) {
      for (final _GlassMember m in batch.members) {
        final Rect rect = _rectOf(m);
        final double maxR = math.min(rect.width, rect.height) / 2.0;
        Radius r(double radii) => Radius.circular(math.min(radii, maxR));
        final RRect rrect = RRect.fromRectAndCorners(
          rect,
          topLeft: r(m.radii[0]),
          topRight: r(m.radii[1]),
          bottomRight: r(m.radii[2]),
          bottomLeft: r(m.radii[3]),
        );
        final Color color = m.tint.a > 0.01 ? m.tint : const Color(0x33FFFFFF);
        canvas.drawRRect(rrect, Paint()..color = color);
        canvas.drawRRect(
          rrect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..color = const Color(0x40FFFFFF),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GlassPainter oldDelegate) => false;
}

/// Identity for lone overflow batches; equality by element so shaders survive.
class _OverflowBatchKey {
  _OverflowBatchKey(this.element);

  final GlassElementState element;

  @override
  bool operator ==(Object other) => other is _OverflowBatchKey && identical(other.element, element);

  @override
  int get hashCode => identityHashCode(element);
}