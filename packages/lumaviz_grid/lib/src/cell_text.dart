part of 'data_grid.dart';

/// What a column's text cells share: the style and settings a [Text] would
/// read from its ancestors, resolved once a build for the whole column, and
/// the `dart:ui` styles built from them once for all its cells.
///
/// A cell drawn from this ([_CellBox] holding a [_CellText]) lays out,
/// paints and reads to a screen reader as `Padding(Align(Text(...)))`
/// would, with two render objects and no layer of its own: a fling builds
/// and lays out several rows of cells a frame, and on a phone the elements,
/// render objects and layers of the longer form cost more than the text.
/// The text settings a grid's cells share, read from the grid's ancestors
/// as [Text.build] reads them, once a build.
final class _CellStyles {
  _CellStyles._({
    required this.style,
    required this.textScaler,
    required this.textDirection,
    required this.textAlign,
    required this.maxLines,
    required this.textWidthBasis,
    required this.textHeightBehavior,
    required this.locale,
    required this.padding,
    required this.selectable,
  });

  /// The settings under [context], or [previous] if they are the same.
  factory _CellStyles.resolve(
    BuildContext context, {
    required TextStyle style,
    required EdgeInsetsGeometry padding,
    _CellStyles? previous,
  }) {
    final DefaultTextStyle defaults = DefaultTextStyle.of(context);
    TextStyle effective = style.inherit ? defaults.style.merge(style) : style;
    if (MediaQuery.boldTextOf(context)) {
      effective = effective.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final double? lineHeight = MediaQuery.maybeLineHeightScaleFactorOverrideOf(
      context,
    );
    final double? letterSpacing = MediaQuery.maybeLetterSpacingOverrideOf(
      context,
    );
    final double? wordSpacing = MediaQuery.maybeWordSpacingOverrideOf(context);
    if (lineHeight != null || letterSpacing != null || wordSpacing != null) {
      effective = effective.merge(
        TextStyle(
          height: lineHeight,
          letterSpacing: letterSpacing,
          wordSpacing: wordSpacing,
        ),
      );
    }
    final _CellStyles next = _CellStyles._(
      style: effective,
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      textAlign: defaults.textAlign ?? TextAlign.start,
      maxLines: defaults.maxLines,
      textWidthBasis: defaults.textWidthBasis,
      textHeightBehavior:
          defaults.textHeightBehavior ??
          DefaultTextHeightBehavior.maybeOf(context),
      locale: Localizations.maybeLocaleOf(context),
      padding: padding,
      selectable: SelectionContainer.maybeOf(context) != null,
    );
    return previous != null && previous._sameAs(next) ? previous : next;
  }

  final TextStyle style;
  final TextScaler textScaler;
  final TextDirection textDirection;
  final TextAlign textAlign;

  /// The [DefaultTextStyle]'s line limit, for columns with none.
  final int? maxLines;
  final TextWidthBasis textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Locale? locale;
  final EdgeInsetsGeometry padding;
  final bool selectable;

  bool _sameAs(_CellStyles other) =>
      other.style == style &&
      other.textScaler == textScaler &&
      other.textDirection == textDirection &&
      other.textAlign == textAlign &&
      other.maxLines == maxLines &&
      other.textWidthBasis == textWidthBasis &&
      other.textHeightBehavior == textHeightBehavior &&
      other.locale == locale &&
      other.padding == padding &&
      other.selectable == selectable;

  final Map<(int?, AlignmentGeometry), _CellStyle> _columns =
      <(int?, AlignmentGeometry), _CellStyle>{};

  /// The settings of a column with [maxLines] and [alignment]. Columns
  /// alike share one, and with it its `dart:ui` styles.
  _CellStyle of(int? maxLines, AlignmentGeometry alignment) =>
      _columns[(maxLines, alignment)] ??= _CellStyle(
        style: style,
        textScaler: textScaler,
        textDirection: textDirection,
        textAlign: textAlign,
        maxLines: maxLines ?? this.maxLines,
        softWrap: maxLines != 1,
        // With no line limit, an ellipsis would cut the text at its first
        // line.
        overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
        textWidthBasis: textWidthBasis,
        textHeightBehavior: textHeightBehavior,
        locale: locale,
        // Wrapped lines keep clear of the row's edges.
        padding:
            (maxLines != 1
                    ? padding.add(const EdgeInsets.symmetric(vertical: 8))
                    : padding)
                .resolve(textDirection),
        alignment: alignment.resolve(textDirection),
        selectable: selectable,
      );
}

/// What a column's text cells share: [_CellStyles] with the column's line
/// limit, padding and alignment, and the `dart:ui` styles built from them
/// once for all its cells.
///
/// A cell drawn from this ([_CellBox] holding a [_CellText]) lays out,
/// paints and reads to a screen reader as `Padding(Align(Text(...)))`
/// would, with two render objects and no layer of its own: a fling builds
/// and lays out several rows of cells a frame, and on a phone the elements,
/// render objects and layers of the longer form cost more than the text.
final class _CellStyle {
  _CellStyle({
    required this.style,
    required this.textScaler,
    required this.textDirection,
    required this.textAlign,
    required this.maxLines,
    required this.softWrap,
    required this.overflow,
    required this.textWidthBasis,
    required this.textHeightBehavior,
    required this.locale,
    required this.padding,
    required this.alignment,
    required this.selectable,
  });

  final TextStyle style;
  final TextScaler textScaler;
  final TextDirection textDirection;
  final TextAlign textAlign;
  final int? maxLines;
  final bool softWrap;
  final TextOverflow overflow;
  final TextWidthBasis textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Locale? locale;
  final EdgeInsets padding;
  final Alignment alignment;

  /// Whether a [SelectionArea] is above the grid. Its cells are then full
  /// [Text] widgets, which take part in selection.
  final bool selectable;

  late final ui.ParagraphStyle paragraphStyle = style.getParagraphStyle(
    textAlign: textAlign,
    textDirection: textDirection,
    textScaler: textScaler,
    maxLines: maxLines,
    textHeightBehavior: textHeightBehavior,
    // No `hyphens:`: Flutter 3.47, the minimum, doesn't have it, and its
    // default, Hyphens.manual, is what TextPainter uses.
    ellipsis: overflow == TextOverflow.ellipsis ? '\u2026' : null,
    locale: locale,
  );

  late final ui.TextStyle textStyle = style.getTextStyle(
    textScaler: textScaler,
  );

  /// Where in its box the text's paint starts, as [TextPainter] puts it: 0
  /// at the left, 1 at the right.
  late final double paintFraction = switch ((textAlign, textDirection)) {
    (TextAlign.left, _) => 0.0,
    (TextAlign.right, _) => 1.0,
    (TextAlign.center, _) => 0.5,
    (TextAlign.start || TextAlign.justify, TextDirection.ltr) => 0.0,
    (TextAlign.start || TextAlign.justify, TextDirection.rtl) => 1.0,
    (TextAlign.end, TextDirection.ltr) => 1.0,
    (TextAlign.end, TextDirection.rtl) => 0.0,
  };

  /// The width a paragraph is laid out at in a box [maxWidth] wide, as
  /// [RenderParagraph] picks it.
  double layoutWidth(double maxWidth) =>
      softWrap || overflow == TextOverflow.ellipsis
      ? maxWidth
      : double.infinity;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _CellStyle &&
          other.style == style &&
          other.textScaler == textScaler &&
          other.textDirection == textDirection &&
          other.textAlign == textAlign &&
          other.maxLines == maxLines &&
          other.softWrap == softWrap &&
          other.overflow == overflow &&
          other.textWidthBasis == textWidthBasis &&
          other.textHeightBehavior == textHeightBehavior &&
          other.locale == locale &&
          other.padding == padding &&
          other.alignment == alignment &&
          other.selectable == selectable;

  @override
  int get hashCode => Object.hash(
    style,
    textScaler,
    textDirection,
    textAlign,
    maxLines,
    softWrap,
    overflow,
    textWidthBasis,
    textHeightBehavior,
    locale,
    padding,
    alignment,
    selectable,
  );
}

/// A text cell: [padding] around a [_CellText] placed by [alignment], as
/// `Padding(Align(...))` places it, in one render object.
class _CellBox extends SingleChildRenderObjectWidget {
  const _CellBox({required this.cell, required _CellText super.child});

  final _CellStyle cell;

  @override
  _RenderCellBox createRenderObject(BuildContext context) =>
      _RenderCellBox(cell.padding, cell.alignment);

  @override
  void updateRenderObject(BuildContext context, _RenderCellBox renderObject) {
    renderObject
      ..padding = cell.padding
      ..alignment = cell.alignment;
  }
}

/// A [RenderPadding] and a [RenderPositionedBox] in one.
class _RenderCellBox extends RenderShiftedBox {
  _RenderCellBox(this._padding, this._alignment) : super(null);

  EdgeInsets _padding;
  set padding(EdgeInsets value) {
    if (value == _padding) return;
    _padding = value;
    markNeedsLayout();
  }

  Alignment _alignment;
  set alignment(Alignment value) {
    if (value == _alignment) return;
    _alignment = value;
    markNeedsLayout();
  }

  /// The size of the area the child is aligned in, and the cell's size.
  (Size, Size) _sizes(BoxConstraints constraints, Size child) {
    final BoxConstraints inner = constraints.deflate(_padding);
    final Size area = Size(
      inner.constrainWidth(
        inner.maxWidth.isFinite ? inner.maxWidth : child.width,
      ),
      inner.constrainHeight(
        inner.maxHeight.isFinite ? inner.maxHeight : child.height,
      ),
    );
    return (
      area,
      constraints.constrain(
        Size(_padding.horizontal + area.width, _padding.vertical + area.height),
      ),
    );
  }

  @override
  void performLayout() {
    final RenderBox? child = this.child;
    final BoxConstraints constraints = this.constraints;
    if (child == null) {
      size = constraints.constrain(_padding.collapsedSize);
      return;
    }
    child.layout(constraints.deflate(_padding).loosen(), parentUsesSize: true);
    final (Size area, Size cell) = _sizes(constraints, child.size);
    size = cell;
    (child.parentData! as BoxParentData).offset =
        Offset(_padding.left, _padding.top) +
        _alignment.alongOffset(area - child.size as Offset);
  }

  @override
  @protected
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final RenderBox? child = this.child;
    if (child == null) return constraints.constrain(_padding.collapsedSize);
    return _sizes(
      constraints,
      child.getDryLayout(constraints.deflate(_padding).loosen()),
    ).$2;
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final RenderBox? child = this.child;
    if (child == null) return null;
    final BoxConstraints loose = constraints.deflate(_padding).loosen();
    final double? childBaseline = child.getDryBaseline(loose, baseline);
    if (childBaseline == null) return null;
    final Size childSize = child.getDryLayout(loose);
    final (Size area, Size _) = _sizes(constraints, childSize);
    return childBaseline +
        _padding.top +
        _alignment.alongOffset(area - childSize as Offset).dy;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      (child?.getMinIntrinsicWidth(math.max(0.0, height - _padding.vertical)) ??
          0) +
      _padding.horizontal;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      (child?.getMaxIntrinsicWidth(math.max(0.0, height - _padding.vertical)) ??
          0) +
      _padding.horizontal;

  @override
  double computeMinIntrinsicHeight(double width) =>
      (child?.getMinIntrinsicHeight(
            math.max(0.0, width - _padding.horizontal),
          ) ??
          0) +
      _padding.vertical;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      (child?.getMaxIntrinsicHeight(
            math.max(0.0, width - _padding.horizontal),
          ) ??
          0) +
      _padding.vertical;
}

/// A cell's text. Still a [Text], so finders and tests see it as one, but
/// drawn by a [_CellLabel] unless a [SelectionArea] is above the grid.
class _CellText extends Text {
  const _CellText(
    super.data, {
    required this.cell,
    super.style,
    super.maxLines,
    super.softWrap,
    super.overflow,
  });

  final _CellStyle cell;

  @override
  Widget build(BuildContext context) => cell.selectable
      ? super.build(context)
      : _CellLabel(text: data!, cell: cell);
}

class _CellLabel extends LeafRenderObjectWidget {
  const _CellLabel({required this.text, required this.cell});

  final String text;
  final _CellStyle cell;

  @override
  _RenderCellLabel createRenderObject(BuildContext context) =>
      _RenderCellLabel(text, cell);

  @override
  void updateRenderObject(BuildContext context, _RenderCellLabel renderObject) {
    renderObject
      ..text = text
      ..cell = cell;
  }
}

/// Lays out, paints and reads as the [RenderParagraph] of a [Text] with
/// [_CellStyle]'s settings would, with one paragraph built from styles the
/// column's cells share.
class _RenderCellLabel extends RenderBox {
  _RenderCellLabel(this._text, this._cell);

  String _text;
  set text(String value) {
    if (value == _text) return;
    _text = value;
    _dropParagraph();
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  _CellStyle _cell;
  set cell(_CellStyle value) {
    if (identical(value, _cell)) return;
    if (value == _cell) {
      // The same settings: keep the paragraph, and take the new styles,
      // which the column's other cells share.
      _cell = value;
      return;
    }
    _cell = value;
    _dropParagraph();
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  ui.Paragraph? _paragraph;
  double _paragraphWidth = double.nan;

  // Whether the text is clipped to the box, as it overflows.
  bool _clips = false;

  void _dropParagraph() {
    _paragraph?.dispose();
    _paragraph = null;
    _paragraphWidth = double.nan;
  }

  /// The paragraph, laid out [width] wide.
  ui.Paragraph _paragraphAt(double width) {
    ui.Paragraph? paragraph = _paragraph;
    if (paragraph == null) {
      final ui.ParagraphBuilder builder = ui.ParagraphBuilder(
        _cell.paragraphStyle,
      )..pushStyle(_cell.textStyle);
      try {
        builder.addText(_text);
      } on ArgumentError {
        // Malformed UTF-16, replaced as [TextSpan.build] replaces it.
        builder.addText('\uFFFD');
      }
      paragraph = _paragraph = builder.build();
    }
    if (width != _paragraphWidth) {
      paragraph.layout(ui.ParagraphConstraints(width: width));
      _paragraphWidth = width;
    }
    return paragraph;
  }

  /// The paragraph laid out as [TextPainter.layout] lays it out between
  /// [minWidth] and [maxWidth], and the width it reports.
  (ui.Paragraph, double) _layoutText(double minWidth, double maxWidth) {
    final _CellStyle cell = _cell;
    final double width = cell.layoutWidth(maxWidth);
    ui.Paragraph paragraph;
    if (!width.isFinite && cell.paintFraction != 0) {
      // Not left as infinitely wide when not left-aligned, as
      // [TextPainter] avoids an infinite paint offset.
      paragraph = _paragraphAt(double.infinity);
      paragraph = _paragraphAt(paragraph.maxIntrinsicWidth);
    } else {
      paragraph = _paragraphAt(width);
    }
    final double content = switch (cell.textWidthBasis) {
      TextWidthBasis.parent => clampDouble(
        paragraph.maxIntrinsicWidth,
        minWidth,
        maxWidth,
      ),
      TextWidthBasis.longestLine => clampDouble(
        paragraph.longestLine,
        minWidth,
        maxWidth,
      ),
    };
    return (paragraph, content);
  }

  @override
  void performLayout() {
    final BoxConstraints constraints = this.constraints;
    final (ui.Paragraph paragraph, double content) = _layoutText(
      constraints.minWidth,
      constraints.maxWidth,
    );
    final Size text = Size(content, paragraph.height);
    size = constraints.constrain(text);
    _clips =
        size.height < text.height ||
        paragraph.didExceedMaxLines ||
        size.width < text.width;
  }

  @override
  @protected
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final (ui.Paragraph paragraph, double content) = _layoutText(
      constraints.minWidth,
      constraints.maxWidth,
    );
    return constraints.constrain(Size(content, paragraph.height));
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => _baseline(
    _layoutText(constraints.minWidth, constraints.maxWidth).$1,
    baseline,
  );

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _baseline(
    _layoutText(constraints.minWidth, constraints.maxWidth).$1,
    baseline,
  );

  static double _baseline(ui.Paragraph paragraph, TextBaseline baseline) =>
      switch (baseline) {
        TextBaseline.alphabetic => paragraph.alphabeticBaseline,
        TextBaseline.ideographic => paragraph.ideographicBaseline,
      };

  // Any layout gives a paragraph's intrinsic widths: one already done will
  // do.
  ui.Paragraph get _anyLayout =>
      _paragraphAt(_paragraphWidth.isNaN ? double.infinity : _paragraphWidth);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _anyLayout.minIntrinsicWidth;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _anyLayout.maxIntrinsicWidth;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _layoutText(width, width).$1.height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _layoutText(width, width).$1.height;

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    // Laid out again if a measure since layout laid the paragraph out at
    // another width.
    final (ui.Paragraph paragraph, double content) = _layoutText(
      constraints.minWidth,
      constraints.maxWidth,
    );
    final double fraction = _cell.paintFraction;
    final double dx = fraction == 0
        ? 0
        : fraction * (content - paragraph.width);
    if (!dx.isFinite) return;
    final Canvas canvas = context.canvas;
    if (_clips) {
      canvas
        ..save()
        ..clipRect(offset & size);
    }
    canvas.drawParagraph(paragraph, offset + Offset(dx, 0));
    if (_clips) canvas.restore();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..label = _text
      ..textDirection = _cell.textDirection;
  }

  @override
  void dispose() {
    _dropParagraph();
    super.dispose();
  }
}
