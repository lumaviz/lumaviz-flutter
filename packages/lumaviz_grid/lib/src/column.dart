part of 'data_grid.dart';

/// Builds the content of a data cell from its [value]. [row] is the row's
/// index in the data.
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
  }) : assert(width > 0, 'A column must have a positive width.');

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

  Object? _valueOf(R row) => value!(row);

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
    return Padding(
      padding: theme.cellPadding,
      child: Align(
        alignment: alignment,
        child: Text(
          _text(typed),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: theme.cellTextStyle,
        ),
      ),
    );
  }

  Widget _buildHeader(LvGridThemeData theme) {
    return Semantics(
      header: true,
      child: Padding(
        padding: theme.cellPadding,
        child: Align(
          alignment: alignment,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: theme.headerTextStyle,
          ),
        ),
      ),
    );
  }
}
