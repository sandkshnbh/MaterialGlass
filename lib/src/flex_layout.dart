import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Custom layout callback for [GlassCustomLayout]. It measures and places its
/// [children] using the supplied callbacks and returns the wanted size.
typedef GlassLayoutCallback =
    Size Function(
      List<RenderBox> children,
      BoxConstraints constraints,
      void Function(int index, BoxConstraints constraints) layoutChild,
      void Function(int index, Offset offset) placeChild,
    );

/// A lightweight multi-child render object whose layout is a plain Dart
/// callback. Gives glass components full control over the space-trading
/// spring layouts (split button, button group, media controls, toolbars and
/// menus) while painting and hit-testing children in list order.
class GlassCustomLayout extends MultiChildRenderObjectWidget {
  const GlassCustomLayout({super.key, required this.layout, required super.children});

  final GlassLayoutCallback layout;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGlassCustomLayout(layout);

  @override
  // ignore: library_private_types_in_public_api
  void updateRenderObject(BuildContext context, covariant _RenderGlassCustomLayout renderObject) {
    renderObject.layoutCallback = layout;
  }
}

class _GlassParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderGlassCustomLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GlassParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GlassParentData> {
  _RenderGlassCustomLayout(this._layoutCallback);

  GlassLayoutCallback _layoutCallback;

  set layoutCallback(GlassLayoutCallback value) {
    _layoutCallback = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GlassParentData) {
      child.parentData = _GlassParentData();
    }
  }

  @override
  void performLayout() {
    final List<RenderBox> children = <RenderBox>[];
    RenderBox? child = firstChild;
    while (child != null) {
      children.add(child);
      child = childAfter(child);
    }
    void layoutChild(int index, BoxConstraints constraints) {
      children[index].layout(constraints, parentUsesSize: true);
    }

    void placeChild(int index, Offset offset) {
      (children[index].parentData! as _GlassParentData).offset = offset;
    }

    final Size wanted = _layoutCallback(children, constraints, layoutChild, placeChild);
    size = constraints.constrain(wanted);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}