import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [overlay] under [base], pulled up by [overlap] so that it straddles the
/// base's bottom edge: the search card over the Search hero, the activity
/// card over the Profile hero. Unlike a translated child, it leaves no gap
/// below, and touches reach the overlay everywhere it is drawn.
class OverlapColumn extends MultiChildRenderObjectWidget {
  OverlapColumn({
    super.key,
    required Widget base,
    required Widget overlay,
    required this.overlap,
  }) : super(children: [base, overlay]);

  final double overlap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderOverlapColumn(overlap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderOverlapColumn renderObject,
  ) => renderObject.overlap = overlap;
}

class _OverlapParentData extends ContainerBoxParentData<RenderBox> {}

/// The render object of [OverlapColumn].
class RenderOverlapColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _OverlapParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _OverlapParentData> {
  RenderOverlapColumn(this._overlap);

  double _overlap;
  set overlap(double value) {
    if (value == _overlap) return;
    _overlap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _OverlapParentData) {
      child.parentData = _OverlapParentData();
    }
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: constraints.maxWidth);

  Size _size(BoxConstraints constraints, Size base, Size overlay) {
    final top = math.max(0.0, base.height - _overlap);
    return constraints.constrain(
      Size(constraints.maxWidth, math.max(base.height, top + overlay.height)),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final base = firstChild!;
    final overlay = childAfter(base)!;
    final inner = _childConstraints(constraints);
    return _size(
      constraints,
      base.getDryLayout(inner),
      overlay.getDryLayout(inner),
    );
  }

  @override
  void performLayout() {
    final base = firstChild!;
    final overlay = childAfter(base)!;
    final inner = _childConstraints(constraints);
    base.layout(inner, parentUsesSize: true);
    overlay.layout(inner, parentUsesSize: true);
    (base.parentData! as _OverlapParentData).offset = Offset.zero;
    (overlay.parentData! as _OverlapParentData).offset = Offset(
      0,
      math.max(0.0, base.size.height - _overlap),
    );
    size = _size(constraints, base.size, overlay.size);
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    final base = firstChild!;
    final overlay = childAfter(base)!;
    return math.max(0.0, base.getMinIntrinsicHeight(width) - _overlap) +
        overlay.getMinIntrinsicHeight(width);
  }

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
