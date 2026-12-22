import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../data.dart';

/// A cell that is one render object: it lays out and paints its text with a
/// `TextPainter`, with the padding applied in paint. Compare `SpikeCell`,
/// which is Padding → Text → RichText → RenderParagraph.
class LeafCell extends LeafRenderObjectWidget {
  const LeafCell(
    this.text, {
    super.key,
    required this.style,
    this.wrap = false,
  });

  final String text;
  final TextStyle style;
  final bool wrap;

  @override
  RenderLeafCell createRenderObject(BuildContext context) =>
      RenderLeafCell(text: text, style: style, wrap: wrap);

  @override
  void updateRenderObject(BuildContext context, RenderLeafCell renderObject) {
    renderObject.update(text: text, style: style, wrap: wrap);
  }
}

class RenderLeafCell extends RenderBox {
  RenderLeafCell({
    required this._text,
    required this._style,
    required this._wrap,
  }) : _painter = TextPainter(textDirection: TextDirection.ltr) {
    _configure();
  }

  String _text;
  TextStyle _style;
  bool _wrap;
  final TextPainter _painter;

  void _configure() {
    _painter
      ..text = TextSpan(text: _text, style: _style)
      ..maxLines = _wrap ? null : 1
      ..ellipsis = _wrap ? null : '\u2026';
  }

  void update({
    required String text,
    required TextStyle style,
    required bool wrap,
  }) {
    if (text == _text && style == _style && wrap == _wrap) return;
    _text = text;
    _style = style;
    _wrap = wrap;
    _configure();
    markNeedsLayout();
  }

  @override
  void performLayout() {
    _painter.layout(maxWidth: math.max(0.0, constraints.maxWidth - 16));
    size = constraints.constrain(
      Size(constraints.maxWidth, _painter.height + 2 * kCellVerticalPadding),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _painter.paint(
      context.canvas,
      offset + const Offset(8, kCellVerticalPadding),
    );
  }

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }
}
