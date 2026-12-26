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

  Object? _valueOf(R row) => value!(row);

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
  /// grid is not sorted by this column.
  Widget _buildHeader(
    LvGridThemeData theme, {
    bool? ascending,
    VoidCallback? onTap,
  }) {
    final Widget text = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: theme.headerTextStyle,
    );
    final Widget content = ascending == null
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(child: text),
              const SizedBox(width: 4),
              _SortArrow(
                ascending: ascending,
                color: theme.headerTextStyle.color ?? const Color(0xFF111827),
                size: (theme.headerTextStyle.fontSize ?? 13) * 0.6,
              ),
            ],
          );
    final String? sortLabel = ascending == null
        ? null
        : (ascending ? 'sorted ascending' : 'sorted descending');
    return Semantics(
      header: true,
      button: onTap != null,
      value: sortLabel,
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

/// A small triangle that points up for ascending and down for descending.
class _SortArrow extends LeafRenderObjectWidget {
  const _SortArrow({
    required this.ascending,
    required this.color,
    required this.size,
  });

  final bool ascending;
  final Color color;
  final double size;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSortArrow(ascending, color, size);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderSortArrow renderObject,
  ) {
    renderObject
      ..ascending = ascending
      ..color = color
      ..arrowSize = size;
  }
}

class _RenderSortArrow extends RenderBox {
  _RenderSortArrow(this._ascending, this._color, this._arrowSize);

  bool get ascending => _ascending;
  bool _ascending;
  set ascending(bool value) {
    if (value == _ascending) return;
    _ascending = value;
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
    final double w = size.width;
    final double h = size.height * 0.7;
    final double top = offset.dy + (size.height - h) / 2;
    final Path path = Path();
    if (_ascending) {
      path
        ..moveTo(offset.dx + w / 2, top)
        ..lineTo(offset.dx + w, top + h)
        ..lineTo(offset.dx, top + h);
    } else {
      path
        ..moveTo(offset.dx, top)
        ..lineTo(offset.dx + w, top)
        ..lineTo(offset.dx + w / 2, top + h);
    }
    path.close();
    context.canvas.drawPath(path, Paint()..color = _color);
  }
}
