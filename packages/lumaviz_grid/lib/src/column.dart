part of 'data_grid.dart';

/// Builds the content of a data cell from its [value]. [row] is the row's
/// index in the data, which a sort does not change.
typedef LvGridCellBuilder<V> = Widget Function(
  BuildContext context,
  V value,
  int row,
);

/// A column of an [LvDataGrid]: its label, how a row's value is read, and
/// how wide it is.
///
/// ![Typed columns, with numbers to the right](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-basic.webp)
///
/// The grid never copies the app's data and keeps no object per row or
/// cell: it calls [value] only for the cells inside the viewport and its
/// cache area.
///
/// ```dart
/// LvGridColumn<Order, double>(
///   id: 'total',
///   label: 'Total',
///   value: (Order o) => o.total,
///   formatter: const LvNumberFormatter(decimals: 2),
///   alignment: AlignmentDirectional.centerEnd,
/// )
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/grid/data-and-columns/).
@immutable
final class LvGridColumn<R, V> {
  /// Creates a column.
  ///
  /// [value] reads the cell's value from a row of [LvDataGrid.rows]. In the
  /// [LvDataGrid.indexed] form, the grid's `cellValue` answers instead and
  /// [value] is not used.
  const LvGridColumn({
    required this.id,
    required this.label,
    this.value,
    this.width = 120,
    this.formatter,
    this.alignment = AlignmentDirectional.centerStart,
    this.cellBuilder,
    this.sortable = true,
    this.compare,
    this.maxLines = 1,
    this.sizesRow = true,
    this.searchable,
    this.resizable = true,
    this.reorderable = true,
    this.minWidth = 40,
    this.maxWidth = double.infinity,
    this.onCommit,
    this.validate,
    this.editorBuilder,
    this.csv,
  }) : assert(width > 0, 'A column must have a positive width.'),
       assert(maxLines == null || maxLines > 0),
       assert(minWidth > 0 && minWidth <= maxWidth);

  /// A stable name for the column, unique in its grid.
  final String id;

  /// The text of the column's header cell.
  final String label;

  /// Reads the cell's value from a row.
  final V Function(R row)? value;

  /// The column's width in logical pixels, until the user resizes it or
  /// [LvGridController.setColumnWidth] sets another.
  final double width;

  /// Turns a value into the cell's text. Without one, the cell shows the
  /// value's `toString()`, and nothing for `null`.
  final LvFormatter<V>? formatter;

  /// Where the text sits in the header and data cells. Numbers usually
  /// read best at [AlignmentDirectional.centerEnd].
  final AlignmentGeometry alignment;

  /// Builds each data cell's content in place of the default text. It
  /// fills the whole cell: the theme's cell padding is not applied.
  final LvGridCellBuilder<V>? cellBuilder;

  /// Whether a tap on the header sorts by this column.
  final bool sortable;

  /// Orders two non-null values, as [Comparable.compare] does. Without it,
  /// numbers, dates and booleans sort by value in a background isolate, and
  /// anything else by its text, without case. With it, the sort runs on the
  /// UI isolate.
  final int Function(V a, V b)? compare;

  /// The most lines the default cell's text may take; `null` for no limit.
  /// Above 1, the text wraps at the column's width, and in a grid with
  /// [LvGridRowSizing.content] the row grows to fit it. Text past the last
  /// line ends with an ellipsis.
  final int? maxLines;

  /// Whether this column's cells count toward a row's height in a grid with
  /// [LvGridRowSizing.content].
  ///
  /// The grid builds these cells for every row in view, even while the
  /// column is scrolled sideways out of view, so a row keeps its height as
  /// the grid scrolls. Set it to false for columns whose cells never need
  /// more than [LvDataGrid.rowHeight], to save that work: their cells take
  /// the row's height.
  final bool sizesRow;

  /// Whether [LvGridController.search] looks in this column's text, as the
  /// column shows it. By default only columns of `String` values are
  /// searched, which costs no formatting; set it to true to search a
  /// number or date column's formatted text as well.
  final bool? searchable;

  /// Whether dragging the end edge of the header resizes the column. A
  /// double-click or double-tap on that edge fits the column to its widest
  /// cell on screen and its header.
  final bool resizable;

  /// Whether the header can be dragged to another place: with a mouse, or
  /// after a long press on touch. Columns move within their side of
  /// [LvDataGrid.pinnedColumns] only.
  final bool reorderable;

  /// The narrowest a resize, a fit or [LvGridController.setColumnWidth]
  /// makes the column. [width] itself may be narrower.
  final double minWidth;

  /// The widest a resize, a fit or [LvGridController.setColumnWidth] makes
  /// the column. [width] itself may be wider.
  final double maxWidth;

  /// Makes the column's cells editable, and takes each edit that is
  /// accepted: [row] is the row's index in the data, and [value] the new
  /// value.
  ///
  /// Store the value where [value] (or the grid's `cellValue`) reads it.
  /// The grid then reads the row again, as after
  /// [LvGridController.rowChanged], so a sort, a filter, the groups and a
  /// content-sized row follow the new value. The grid never writes to the
  /// data itself.
  ///
  /// An edit starts with a double-click or double-tap on the cell, Enter or
  /// F2 on the cell with keyboard focus, or by typing on it, which puts the
  /// text typed in place of the value. Enter commits and moves focus down,
  /// Tab commits and moves it along the row, and Escape cancels; focus
  /// leaving the editor, or the editor scrolling out of view, commits. A
  /// value that is not accepted waits with its message, and the next tap,
  /// Enter or F2 on the grid brings its editor back. Columns of `String`, `int`, `double`,
  /// `num` and `bool` values have a built-in editor, on one line; any other
  /// type needs [editorBuilder].
  final void Function(int row, V value)? onCommit;

  /// Checks a value before it is committed: returns why it is not accepted,
  /// which keeps the editor open with that message below the cell, or
  /// `null` to accept it.
  final String? Function(V value)? validate;

  /// Builds the cell's editor in place of the built-in one. See
  /// [LvGridEditorBuilder].
  final LvGridEditorBuilder<V>? editorBuilder;

  /// The text of this column's values in [LvGridController.csv], in place
  /// of the default: numbers as Dart writes them, without a trailing `.0`
  /// (`1234.5`, `3`), the same on the web; dates in ISO 8601; `true` and
  /// `false`; strings as they are; and any other value through [formatter],
  /// or its `toString()`. A blank value, `null` or NaN, is always an empty
  /// field, and this is not called for it.
  final String Function(V value)? csv;

  bool get _searchable => searchable ?? <V>[] is List<String?>;

  /// Whether the column is editable but has no editor for its values.
  bool get _missingEditor => onCommit != null && _editorKind == null;

  /// The editor this column's cells get, or `null` when they are not
  /// editable.
  _EditorKind? get _editorKind {
    if (onCommit == null) return null;
    if (editorBuilder != null) return _EditorKind.custom;
    if (<V>[] is List<String?>) return _EditorKind.text;
    if (<V>[] is List<num?>) return _EditorKind.number;
    if (<V>[] is List<bool?>) return _EditorKind.check;
    return null;
  }

  /// Starts editing the cell of data row [row] that holds [value], with
  /// [typed] in place of the value.
  _Edit _openEdit(int row, Object? value, {String? typed}) {
    final _EditorKind kind = _editorKind!;
    final V start = value as V;
    final _Edit edit = _Edit(
      row: row,
      columnId: id,
      kind: kind,
      value: value,
      typed: typed,
      text: kind == _EditorKind.text || kind == _EditorKind.number
          ? typed ?? (start == null ? '' : start.toString())
          : null,
    );
    if (kind == _EditorKind.custom) {
      edit.public = LvGridCellEdit<V>._(edit, start);
    }
    return edit;
  }

  /// Hands [edit]'s value to [onCommit], or says why it is not accepted.
  String? _commit(_Edit edit) {
    final V value;
    switch (edit.kind) {
      case _EditorKind.text:
        value = edit.text!.text as V;
      case _EditorKind.number:
        final String text = edit.text!.text.trim();
        final bool whole = <V>[] is List<int?>;
        if (text.isEmpty) {
          if (null is! V) {
            return whole ? 'Enter a whole number' : 'Enter a number';
          }
          value = null as V;
        } else {
          final num? parsed = whole
              ? int.tryParse(text)
              : <V>[] is List<double?>
              ? double.tryParse(text)
              : num.tryParse(text);
          if (parsed == null) {
            return whole ? 'Enter a whole number' : 'Enter a number';
          }
          value = parsed as V;
        }
      case _EditorKind.check || _EditorKind.custom:
        value = edit.value as V;
    }
    final String? problem = validate?.call(value);
    if (problem != null) return problem;
    onCommit!(edit.row, value);
    return null;
  }

  /// The editor of [edit]'s cell, inside its frame.
  Widget _buildEditor(
    BuildContext context,
    _Edit edit,
    LvGridThemeData theme, {
    required VoidCallback onSubmitted,
    required VoidCallback onToggle,
  }) {
    switch (edit.kind) {
      case _EditorKind.custom:
        return editorBuilder!(context, edit.public! as LvGridCellEdit<V>);
      case _EditorKind.check:
        return _CheckEditor(
          edit: edit,
          theme: theme,
          alignment: alignment,
          onToggle: onToggle,
        );
      case _EditorKind.text || _EditorKind.number:
        return _TextEditor(
          edit: edit,
          theme: theme,
          alignment: alignment,
          keyboardType: edit.kind == _EditorKind.text
              ? TextInputType.text
              : TextInputType.numberWithOptions(
                  signed: true,
                  decimal: <V>[] is! List<int?>,
                ),
          onSubmitted: onSubmitted,
        );
    }
  }

  /// The width of the column when [LvGridController.columnWidths] gives it
  /// [set], or [width] when it gives none.
  double _widthFrom(double? set) =>
      set == null ? width : set.clamp(minWidth, maxWidth);

  Object? _valueOf(R row) => value!(row);

  /// The text the default cell shows for [value]; `null` when it is blank.
  String? _textOf(Object? value) => value == null ? null : _text(value as V);

  int Function(Object? a, Object? b)? get _comparator {
    final int Function(V a, V b)? compare = this.compare;
    if (compare == null) return null;
    return (Object? a, Object? b) => compare(a as V, b as V);
  }

  /// The text of [value] in a CSV export.
  String _csvText(Object? value) {
    if (value == null || (value is double && value.isNaN)) return '';
    final String Function(V value)? csv = this.csv;
    if (csv != null) return csv(value as V);
    if (value is String) return value;
    if (value is double) {
      // As the web writes them: whole numbers without `.0`, and no -0.
      if (value == 0) return '0';
      final String text = value.toString();
      return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
    }
    if (value is int || value is bool) return value.toString();
    if (value is DateTime) return value.toIso8601String();
    return _text(value as V);
  }

  String _text(V value) {
    if (value == null) return '';
    final LvFormatter<V>? formatter = this.formatter;
    return formatter == null ? value.toString() : formatter.format(value);
  }

  Widget _buildCell(
    BuildContext context,
    Object? value,
    int row,
    LvGridThemeData theme,
    _CellStyle text,
  ) {
    final V typed = value as V;
    final LvGridCellBuilder<V>? builder = cellBuilder;
    if (builder != null) return builder(context, typed, row);
    final bool wraps = maxLines != 1;
    return _CellBox(
      cell: text,
      child: _CellText(
        _text(typed),
        cell: text,
        style: theme.cellTextStyle,
        maxLines: maxLines,
        softWrap: wraps,
        // With no line limit, an ellipsis would cut the text at its first
        // line.
        overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
      ),
    );
  }

  /// The header cell. [ascending] is the sort shown on it: `null` when the
  /// grid is not sorted by this column. [filtered] shows a funnel.
  /// [gestures] resize the column from its end edge and drag it to another
  /// place, as [resizable] and [reorderable] allow; [dragging] marks the
  /// header while it is dragged. [actions] are offered to screen readers.
  Widget _buildHeader(
    LvGridThemeData theme, {
    bool? ascending,
    bool filtered = false,
    VoidCallback? onTap,
    _HeaderGestures? gestures,
    bool dragging = false,
    Map<CustomSemanticsAction, VoidCallback>? actions,
  }) {
    final Widget text = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: theme.headerTextStyle,
    );
    final Color color = theme.headerTextStyle.color ?? const Color(0xFF111827);
    final double size = (theme.headerTextStyle.fontSize ?? 13) * 0.6;
    final Widget content = ascending == null && !filtered
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(child: text),
              if (ascending != null) ...<Widget>[
                const SizedBox(width: 4),
                _HeaderMark(
                  shape: ascending ? _MarkShape.up : _MarkShape.down,
                  color: color,
                  size: size,
                ),
              ],
              if (filtered) ...<Widget>[
                const SizedBox(width: 4),
                _HeaderMark(shape: _MarkShape.funnel, color: color, size: size),
              ],
            ],
          );
    final String value = <String>[
      if (ascending != null)
        ascending ? 'sorted ascending' : 'sorted descending',
      if (filtered) 'filtered',
    ].join(', ');
    Widget cell = Padding(
      padding: theme.cellPadding,
      child: Align(alignment: alignment, child: content),
    );
    if (dragging) cell = ColoredBox(color: theme.selectionColor, child: cell);
    return _headerChrome(
      cell,
      gestures: gestures,
      moves: reorderable,
      resizes: resizable,
      onTap: onTap,
      value: value.isEmpty ? null : value,
      actions: actions,
    );
  }
}

/// A header cell's gestures and semantics: [onTap], moving its column or
/// group by a mouse drag or a long press when [moves], and an edge at its
/// end that resizes when [resizes].
Widget _headerChrome(
  Widget cell, {
  required _HeaderGestures? gestures,
  required bool moves,
  required bool resizes,
  VoidCallback? onTap,
  String? value,
  Map<CustomSemanticsAction, VoidCallback>? actions,
}) {
  final _HeaderGestures? g = gestures;
  final bool drags = g != null && moves;
  final Widget header = Semantics(
    header: true,
    button: onTap != null,
    value: value,
    customSemanticsActions: actions == null || actions.isEmpty ? null : actions,
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory>{
        if (onTap != null)
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                TapGestureRecognizer.new,
                (TapGestureRecognizer t) => t.onTap = onTap,
              ),
        // A mouse drags a header right away; on touch a drag scrolls, so
        // a header moves after a long press.
        if (drags)
          HorizontalDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                HorizontalDragGestureRecognizer
              >(
                () => HorizontalDragGestureRecognizer(
                  supportedDevices: const <PointerDeviceKind>{
                    PointerDeviceKind.mouse,
                  },
                ),
                (HorizontalDragGestureRecognizer d) => d
                  ..onStart = ((DragStartDetails e) =>
                      g.onMoveStart(e.globalPosition))
                  ..onUpdate = ((DragUpdateDetails e) =>
                      g.onMove(e.globalPosition))
                  ..onEnd = ((DragEndDetails _) => g.onMoveEnd())
                  ..onCancel = g.onMoveCancel,
              ),
        if (drags)
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                LongPressGestureRecognizer.new,
                (LongPressGestureRecognizer l) => l
                  ..onLongPressStart = ((LongPressStartDetails e) =>
                      g.onMoveStart(e.globalPosition))
                  ..onLongPressMoveUpdate = ((LongPressMoveUpdateDetails e) =>
                      g.onMove(e.globalPosition))
                  ..onLongPressEnd = ((LongPressEndDetails _) => g.onMoveEnd())
                  ..onLongPressCancel = g.onMoveCancel,
              ),
      },
      child: cell,
    ),
  );
  if (g == null || !resizes) return header;
  return Stack(
    fit: StackFit.expand,
    children: <Widget>[
      header,
      PositionedDirectional(
        end: 0,
        top: 0,
        bottom: 0,
        width: _resizeHandleWidth,
        child: ExcludeSemantics(
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // A click on the edge doesn't sort.
              onTap: () {},
              // The edge follows the pointer from where it went down.
              dragStartBehavior: DragStartBehavior.down,
              onDoubleTap: g.onFit,
              onHorizontalDragStart: (DragStartDetails _) => g.onResizeStart(),
              onHorizontalDragUpdate: (DragUpdateDetails e) =>
                  g.onResize(e.primaryDelta ?? 0),
              onHorizontalDragEnd: (DragEndDetails _) => g.onResizeEnd(),
              onHorizontalDragCancel: g.onResizeEnd,
            ),
          ),
        ),
      ),
    ],
  );
}

/// How wide the strip at a header's end edge is that resizes its column:
/// wider where fingers do it.
double get _resizeHandleWidth => switch (defaultTargetPlatform) {
  TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => 20,
  _ => 8,
};

/// What dragging a header does, besides the tap that sorts: resizing from
/// its end edge, with a fit on a double-click there, and moving it.
final class _HeaderGestures {
  const _HeaderGestures({
    required this.onResizeStart,
    required this.onResize,
    required this.onResizeEnd,
    required this.onFit,
    required this.onMoveStart,
    required this.onMove,
    required this.onMoveEnd,
    required this.onMoveCancel,
  });

  final VoidCallback onResizeStart;

  /// Gets how far the edge moved since the last call.
  final ValueChanged<double> onResize;
  final VoidCallback onResizeEnd;
  final VoidCallback onFit;

  /// Get the pointer's global position.
  final ValueChanged<Offset> onMoveStart;
  final ValueChanged<Offset> onMove;
  final VoidCallback onMoveEnd;
  final VoidCallback onMoveCancel;
}

enum _MarkShape { up, down, right, left, funnel }

/// A small mark after a header's label: a triangle that points up for an
/// ascending sort and down for a descending one, or a funnel for a filter.
/// Group headers point it towards the end when collapsed (right, or left
/// from right to left) and down when expanded.
class _HeaderMark extends LeafRenderObjectWidget {
  const _HeaderMark({
    required this.shape,
    required this.color,
    required this.size,
  });

  final _MarkShape shape;
  final Color color;
  final double size;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeaderMark(shape, color, size);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderHeaderMark renderObject,
  ) {
    renderObject
      ..shape = shape
      ..color = color
      ..arrowSize = size;
  }
}

class _RenderHeaderMark extends RenderBox {
  _RenderHeaderMark(this._shape, this._color, this._arrowSize);

  _MarkShape get shape => _shape;
  _MarkShape _shape;
  set shape(_MarkShape value) {
    if (value == _shape) return;
    _shape = value;
    markNeedsPaint();
  }

  Color get color => _color;
  Color _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  double get arrowSize => _arrowSize;
  double _arrowSize;
  set arrowSize(double value) {
    if (value == _arrowSize) return;
    _arrowSize = value;
    markNeedsLayout();
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(Size.square(_arrowSize));

  @override
  double computeMinIntrinsicWidth(double height) => _arrowSize;

  @override
  double computeMaxIntrinsicWidth(double height) => _arrowSize;

  @override
  double computeMinIntrinsicHeight(double width) => _arrowSize;

  @override
  double computeMaxIntrinsicHeight(double width) => _arrowSize;

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final double x = offset.dx;
    final double w = size.width;
    final Path path = Path();
    switch (_shape) {
      case _MarkShape.up || _MarkShape.down:
        final double h = size.height * 0.7;
        final double top = offset.dy + (size.height - h) / 2;
        if (_shape == _MarkShape.up) {
          path
            ..moveTo(x + w / 2, top)
            ..lineTo(x + w, top + h)
            ..lineTo(x, top + h);
        } else {
          path
            ..moveTo(x, top)
            ..lineTo(x + w, top)
            ..lineTo(x + w / 2, top + h);
        }
      case _MarkShape.right:
        final double h = size.height;
        final double left = x + (w - w * 0.7) / 2;
        path
          ..moveTo(left, offset.dy)
          ..lineTo(left + w * 0.7, offset.dy + h / 2)
          ..lineTo(left, offset.dy + h);
      case _MarkShape.left:
        final double h = size.height;
        final double right = x + w - (w - w * 0.7) / 2;
        path
          ..moveTo(right, offset.dy)
          ..lineTo(right - w * 0.7, offset.dy + h / 2)
          ..lineTo(right, offset.dy + h);
      case _MarkShape.funnel:
        // A wide top narrowing to a stem.
        final double top = offset.dy;
        final double h = size.height;
        path
          ..moveTo(x, top)
          ..lineTo(x + w, top)
          ..lineTo(x + w * 0.6, top + h * 0.5)
          ..lineTo(x + w * 0.6, top + h)
          ..lineTo(x + w * 0.4, top + h * 0.85)
          ..lineTo(x + w * 0.4, top + h * 0.5);
    }
    path.close();
    context.canvas.drawPath(path, Paint()..color = _color);
  }
}
