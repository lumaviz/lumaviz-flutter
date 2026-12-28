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
/// The grid never copies the app's data and keeps no object per row or
/// cell: it calls [value] only for the cells inside the viewport and its
/// cache area.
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
  }) : assert(width > 0, 'A column must have a positive width.'),
       assert(maxLines == null || maxLines > 0);

  /// A stable name for the column, unique in its grid.
  final String id;

  /// The text of the column's header cell.
  final String label;

  /// Reads the cell's value from a row.
  final V Function(R row)? value;

  /// The column's width in logical pixels.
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

  bool get _searchable => searchable ?? <V>[] is List<String?>;

  Object? _valueOf(R row) => value!(row);

  /// The text the default cell shows for [value]; `null` when it is blank.
  String? _textOf(Object? value) => value == null ? null : _text(value as V);

  int Function(Object? a, Object? b)? get _comparator {
    final int Function(V a, V b)? compare = this.compare;
    if (compare == null) return null;
    return (Object? a, Object? b) => compare(a as V, b as V);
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
  ) {
    final V typed = value as V;
    final LvGridCellBuilder<V>? builder = cellBuilder;
    if (builder != null) return builder(context, typed, row);
    final bool wraps = maxLines != 1;
    return Padding(
      // Wrapped lines keep clear of the row's edges.
      padding: wraps
          ? theme.cellPadding.add(const EdgeInsets.symmetric(vertical: 8))
          : theme.cellPadding,
      child: Align(
        alignment: alignment,
        child: Text(
          _text(typed),
          maxLines: maxLines,
          softWrap: wraps,
          // With no line limit, an ellipsis would cut the text at its first
          // line.
          overflow: maxLines == null
              ? TextOverflow.clip
              : TextOverflow.ellipsis,
          style: theme.cellTextStyle,
        ),
      ),
    );
  }

  /// The header cell. [ascending] is the sort shown on it: `null` when the
  /// grid is not sorted by this column. [filtered] shows a funnel.
  Widget _buildHeader(
    LvGridThemeData theme, {
    bool? ascending,
    bool filtered = false,
    VoidCallback? onTap,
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
    return Semantics(
      header: true,
      button: onTap != null,
      value: value.isEmpty ? null : value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: theme.cellPadding,
          child: Align(alignment: alignment, child: content),
        ),
      ),
    );
  }
}

enum _MarkShape { up, down, right, funnel }

/// A small mark after a header's label: a triangle that points up for an
/// ascending sort and down for a descending one, or a funnel for a filter.
/// Group headers point it right when collapsed and down when expanded.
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
