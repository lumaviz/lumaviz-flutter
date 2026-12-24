import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

part 'column.dart';
part 'controller.dart';
part 'render_grid.dart';

/// Reads the value of the cell at [row] and [column] in the
/// [LvDataGrid.indexed] form.
typedef LvGridCellValue = Object? Function(int row, int column);

/// A data grid that scrolls a million rows within the frame budget.
///
/// The grid reads the app's data where it already lives. The default
/// constructor takes the app's `List<R>` and reads each cell through its
/// column's [LvGridColumn.value]. The [LvDataGrid.indexed] form suits data
/// with no row objects at all, such as typed lists, server pages or a
/// database cursor: the app answers by row and column index. Either way, the
/// grid builds widgets only for the cells in the viewport and its cache
/// area, and keeps nothing per row.
///
/// The header row stays on top while the rows scroll, and the first
/// [pinnedColumns] columns stay at the start while the others scroll
/// sideways. Rows have a fixed height.
///
/// When the rows change in place, tell the grid through an
/// [LvGridController]. A new list, or new columns, only need a rebuild.
///
/// Colours, text styles and padding come from [LvGridThemeData], through
/// the nearest [LvTheme].
///
/// ```dart
/// LvDataGrid<Order>(
///   rows: orders,
///   pinnedColumns: 1,
///   columns: [
///     LvGridColumn<Order, String>(id: 'id', label: 'Order', value: (o) => o.id),
///     LvGridColumn<Order, double>(
///       id: 'total',
///       label: 'Total',
///       value: (o) => o.total,
///       formatter: const LvNumberFormatter(decimals: 2),
///       alignment: AlignmentDirectional.centerEnd,
///     ),
///   ],
/// )
/// ```
class LvDataGrid<R> extends StatefulWidget {
  /// A grid over the app's [rows], read in place through each column's
  /// [LvGridColumn.value].
  const LvDataGrid({
    super.key,
    required List<R> this.rows,
    required this.columns,
    this.controller,
    this.rowHeight = 36,
    this.headerHeight = 40,
    this.pinnedColumns = 0,
    this.verticalController,
    this.horizontalController,
  }) : rowCount = null,
       cellValue = null,
       assert(rowHeight > 0),
       assert(headerHeight >= 0),
       assert(pinnedColumns >= 0);

  /// A grid of [rowCount] rows whose cells [cellValue] reads by row and
  /// column index. Columns need no [LvGridColumn.value] here.
  const LvDataGrid.indexed({
    super.key,
    required int this.rowCount,
    required this.columns,
    required LvGridCellValue this.cellValue,
    this.controller,
    this.rowHeight = 36,
    this.headerHeight = 40,
    this.pinnedColumns = 0,
    this.verticalController,
    this.horizontalController,
  }) : rows = null,
       assert(rowCount >= 0),
       assert(rowHeight > 0),
       assert(headerHeight >= 0),
       assert(pinnedColumns >= 0);

  /// The app's rows, read in place and never copied. `null` in the
  /// [LvDataGrid.indexed] form.
  final List<R>? rows;

  /// The number of rows in the [LvDataGrid.indexed] form; `null` otherwise.
  final int? rowCount;

  /// Reads a cell's value in the [LvDataGrid.indexed] form; `null`
  /// otherwise.
  final LvGridCellValue? cellValue;

  /// The columns, from the start edge.
  final List<LvGridColumn<R, Object?>> columns;

  /// Tells the grid about rows inserted, removed or changed in place.
  final LvGridController? controller;

  /// The height of every data row.
  final double rowHeight;

  /// The height of the header row. Zero hides it.
  final double headerHeight;

  /// How many columns, from the start, stay in place while the others
  /// scroll sideways.
  final int pinnedColumns;

  /// Controls the vertical scroll position. The grid makes its own when
  /// this is `null`.
  final ScrollController? verticalController;

  /// Controls the horizontal scroll position. The grid makes its own when
  /// this is `null`.
  final ScrollController? horizontalController;

  @override
  State<LvDataGrid<R>> createState() => _LvDataGridState<R>();
}

class _LvDataGridState<R> extends State<LvDataGrid<R>> {
  ScrollController? _ownVertical;
  ScrollController? _ownHorizontal;
  final _GridAnchor _anchor = _GridAnchor();

  ScrollController get _vertical =>
      widget.verticalController ?? (_ownVertical ??= ScrollController());
  ScrollController get _horizontal =>
      widget.horizontalController ?? (_ownHorizontal ??= ScrollController());

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onRowsChanged);
  }

  @override
  void didUpdateWidget(LvDataGrid<R> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onRowsChanged);
      widget.controller?.addListener(_onRowsChanged);
    }
    if (widget.verticalController != null && _ownVertical != null) {
      _ownVertical!.dispose();
      _ownVertical = null;
    }
    if (widget.horizontalController != null && _ownHorizontal != null) {
      _ownHorizontal!.dispose();
      _ownHorizontal = null;
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onRowsChanged);
    _ownVertical?.dispose();
    _ownHorizontal?.dispose();
    super.dispose();
  }

  void _onRowsChanged() {
    final List<_RowChange> changes = widget.controller!._takePending();
    if (changes.isNotEmpty && _vertical.hasClients) {
      final double pixels = _vertical.position.pixels;
      // At the very top, new rows come into view; below it, the first row
      // on screen stays where it is.
      if (pixels > 0) {
        int first = (pixels / widget.rowHeight).floor();
        int shift = 0;
        for (final _RowChange change in changes) {
          if (change.count > 0) {
            if (change.index <= first) {
              shift += change.count;
              first += change.count;
            }
          } else {
            final int above = (first - change.index).clamp(0, -change.count);
            shift -= above;
            first -= above;
          }
        }
        _anchor.pending += shift * widget.rowHeight;
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final LvGridThemeData theme = LvTheme.of(context).grid;
    final List<LvGridColumn<R, Object?>> columns = widget.columns;
    final List<R>? rows = widget.rows;
    final LvGridCellValue? cellValue = widget.cellValue;
    final int rowCount = rows?.length ?? widget.rowCount!;
    assert(
      rows == null ||
          columns.every((LvGridColumn<R, Object?> c) => c.value != null),
      'Every column of an LvDataGrid over rows needs a value function.',
    );

    return _GridScrollView(
      vertical: _vertical,
      horizontal: _horizontal,
      delegate: TwoDimensionalChildBuilderDelegate(
        maxXIndex: columns.length - 1,
        maxYIndex: rowCount,
        builder: (BuildContext context, ChildVicinity vicinity) {
          final LvGridColumn<R, Object?> column = columns[vicinity.xIndex];
          if (vicinity.yIndex == 0) return column._buildHeader(theme);
          final int row = vicinity.yIndex - 1;
          final Object? value = rows != null
              ? column._valueOf(rows[row])
              : cellValue!(row, vicinity.xIndex);
          return column._buildCell(context, value, row, theme);
        },
      ),
      columnWidths: <double>[
        for (final LvGridColumn<R, Object?> c in columns) c.width,
      ],
      rowCount: rowCount,
      rowHeight: widget.rowHeight,
      headerHeight: widget.headerHeight,
      pinnedColumns: widget.pinnedColumns,
      theme: theme,
      anchor: _anchor,
    );
  }
}

/// A scroll correction the grid owes the vertical position, in pixels, from
/// rows inserted or removed above the first row on screen. Layout takes it.
class _GridAnchor {
  double pending = 0;

  double take() {
    final double value = pending;
    pending = 0;
    return value;
  }
}

class _GridScrollView extends TwoDimensionalScrollView {
  _GridScrollView({
    required ScrollController vertical,
    required ScrollController horizontal,
    required super.delegate,
    required this.columnWidths,
    required this.rowCount,
    required this.rowHeight,
    required this.headerHeight,
    required this.pinnedColumns,
    required this.theme,
    required this.anchor,
  }) : super(
         verticalDetails: ScrollableDetails.vertical(controller: vertical),
         horizontalDetails: ScrollableDetails.horizontal(
           controller: horizontal,
         ),
       );

  final List<double> columnWidths;
  final int rowCount;
  final double rowHeight;
  final double headerHeight;
  final int pinnedColumns;
  final LvGridThemeData theme;
  final _GridAnchor anchor;

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset verticalOffset,
    ViewportOffset horizontalOffset,
  ) {
    return _GridViewport(
      verticalOffset: verticalOffset,
      verticalAxisDirection: AxisDirection.down,
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: AxisDirection.right,
      delegate: delegate,
      mainAxis: mainAxis,
      clipBehavior: clipBehavior,
      columnWidths: columnWidths,
      rowCount: rowCount,
      rowHeight: rowHeight,
      headerHeight: headerHeight,
      pinnedColumns: pinnedColumns,
      theme: theme,
      anchor: anchor,
    );
  }
}

class _GridViewport extends TwoDimensionalViewport {
  const _GridViewport({
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.delegate,
    required super.mainAxis,
    super.clipBehavior,
    required this.columnWidths,
    required this.rowCount,
    required this.rowHeight,
    required this.headerHeight,
    required this.pinnedColumns,
    required this.theme,
    required this.anchor,
  });

  final List<double> columnWidths;
  final int rowCount;
  final double rowHeight;
  final double headerHeight;
  final int pinnedColumns;
  final LvGridThemeData theme;
  final _GridAnchor anchor;

  @override
  RenderTwoDimensionalViewport createRenderObject(BuildContext context) {
    return _RenderGrid(
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: horizontalAxisDirection,
      verticalOffset: verticalOffset,
      verticalAxisDirection: verticalAxisDirection,
      delegate: delegate,
      mainAxis: mainAxis,
      childManager: context as TwoDimensionalChildManager,
      clipBehavior: clipBehavior,
      columnWidths: columnWidths,
      rowCount: rowCount,
      rowHeight: rowHeight,
      headerHeight: headerHeight,
      pinnedColumns: pinnedColumns,
      theme: theme,
      anchor: anchor,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGrid renderObject,
  ) {
    renderObject
      ..horizontalOffset = horizontalOffset
      ..horizontalAxisDirection = horizontalAxisDirection
      ..verticalOffset = verticalOffset
      ..verticalAxisDirection = verticalAxisDirection
      ..mainAxis = mainAxis
      ..delegate = delegate
      ..clipBehavior = clipBehavior
      ..columnWidths = columnWidths
      ..rowCount = rowCount
      ..rowHeight = rowHeight
      ..headerHeight = headerHeight
      ..pinnedColumns = pinnedColumns
      ..theme = theme
      ..anchor = anchor;
  }
}
