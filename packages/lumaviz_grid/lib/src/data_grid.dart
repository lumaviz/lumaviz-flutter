import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Display;

import 'package:flutter/foundation.dart'
    show
        TargetPlatform,
        ValueListenable,
        clampDouble,
        compute,
        defaultTargetPlatform,
        listEquals,
        mapEquals,
        setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

part 'cell_text.dart';
part 'column.dart';
part 'controller.dart';
part 'csv.dart';
part 'edit.dart';
part 'filter.dart';
part 'group.dart';
part 'header_group.dart';
part 'keys.dart';
part 'pacing.dart';
part 'pager.dart';
part 'render_grid.dart';
part 'row_heights.dart';
part 'selection.dart';
part 'sort.dart';

/// Reads the value of the cell at [row] and [column] in the
/// [LvDataGrid.indexed] form.
typedef LvGridCellValue = Object? Function(int row, int column);

/// A data grid that scrolls a million rows within the frame budget.
///
/// ![A data grid with chips, meters and sparklines](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-cell_builders.webp)
///
/// The grid reads the app's data where it already lives. The default
/// constructor takes the app's `List<R>` and reads each cell through its
/// column's [LvGridColumn.value]. The [LvDataGrid.indexed] form suits data
/// with no row objects at all, such as typed lists, server pages or a
/// database cursor: the app answers by row and column index. Either way, the
/// grid builds widgets only for the cells in the viewport and its cache
/// area, and keeps nothing per row.
///
/// The header row stays on top while the rows scroll, with [headerGroups]
/// stacked above it, the first [frozenRows] rows stay under it, and the
/// first [pinnedColumns] columns stay at the start while the others scroll
/// sideways. Rows are [rowHeight] tall, or, with [LvGridRowSizing.content],
/// as tall as their content: heights are kept per data row, so a sort keeps
/// them, and every lookup stays O(log n) at a million rows.
///
/// A tap on a column's header sorts by it: ascending, then descending, then
/// the data's own order. The sorted order is an index array, computed off
/// the UI isolate for numbers and dates; the app's list is never reordered.
///
/// With a [selection] behaviour, taps and keys select rows. The grid takes
/// keyboard focus on a tap or through Tab: arrow keys move from cell to
/// cell, and from the first row up to the header, where Space or Enter
/// sorts; Home, End, Page Up and Page Down jump, and the cell with focus
/// scrolls into view with a ring around it.
///
/// A column with an [LvGridColumn.onCommit] is editable: a double-click,
/// Enter, F2 or typing on a cell opens an editor in it, and the value the
/// user commits goes to the app to store. The grid then reads the row
/// again; it never writes to the data.
///
/// When the rows change in place, tell the grid through an
/// [LvGridController], which also holds the sort, the filters and the
/// selection, shows the rows a page at a time ([LvGridController.pageSize],
/// with an [LvGridPager] to turn them), and exports the rows shown as CSV
/// ([LvGridController.csv]). A new list, or new columns, only need a
/// rebuild.
///
/// In a right-to-left [Directionality], the grid mirrors: the columns run
/// from the right edge, with the pinned ones there, and the horizontal
/// scroll position counts from it, as a horizontal list's does. Header
/// groups, resize edges, the drop line, group headers and the focus ring
/// mirror with them, arrow keys and the column shortcuts follow the screen,
/// and screen readers read from the right.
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
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/grid/).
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
    this.frozenRows = 0,
    this.headerGroups = const <LvGridHeaderGroup>[],
    this.rowSizing = LvGridRowSizing.fixed,
    this.selection,
    this.verticalController,
    this.horizontalController,
  }) : rowCount = null,
       cellValue = null,
       assert(rowHeight > 0),
       assert(headerHeight >= 0),
       assert(pinnedColumns >= 0),
       assert(frozenRows >= 0);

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
    this.frozenRows = 0,
    this.headerGroups = const <LvGridHeaderGroup>[],
    this.rowSizing = LvGridRowSizing.fixed,
    this.selection,
    this.verticalController,
    this.horizontalController,
  }) : rows = null,
       assert(rowCount >= 0),
       assert(rowHeight > 0),
       assert(headerHeight >= 0),
       assert(pinnedColumns >= 0),
       assert(frozenRows >= 0);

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

  /// Holds the sort, and tells the grid about rows inserted, removed or
  /// changed in place. The grid keeps its own when this is `null`.
  final LvGridController? controller;

  /// The height of every data row; with [LvGridRowSizing.content], the
  /// least height of a row, and the height a row counts for until it has
  /// been laid out.
  final double rowHeight;

  /// Whether rows are all [rowHeight] tall or as tall as their content.
  ///
  /// With [LvGridRowSizing.content], a row is as tall as the tallest of its
  /// cells in the columns with [LvGridColumn.sizesRow], and cells get an
  /// unbounded height to size themselves in, as in a list: a cell that
  /// expands to fill its height must be given one. A row is measured when
  /// it first comes into view and again after
  /// [LvGridController.rowChanged], a reset, new rows, new column widths or
  /// a new text scale.
  final LvGridRowSizing rowSizing;

  /// How taps and keys select rows; `null` selects none. The selection
  /// lives in [controller], so it can also be set in code.
  final LvGridSelectionBehavior? selection;

  /// The height of the header row, and of each row of [headerGroups].
  /// Zero hides the header.
  final double headerHeight;

  /// Headers over groups of columns, stacked above the columns' own
  /// headers: each level of groups adds a header row. A group's columns
  /// stay together when they move. See [LvGridHeaderGroup].
  final List<LvGridHeaderGroup> headerGroups;

  /// How many columns, from the start, stay in place while the others
  /// scroll sideways.
  final int pinnedColumns;

  /// How many rows, from the top of those shown, stay in place under the
  /// header while the others scroll.
  ///
  /// They are the first rows in the order shown, so after a sort or a
  /// filter, other rows may be frozen. While the grid is grouped, a group's
  /// header row counts as a row. Only as many freeze as fit in half the
  /// height below the header, so the other rows always have room.
  final int frozenRows;

  /// Controls the vertical scroll position. The grid makes its own when
  /// this is `null`.
  final ScrollController? verticalController;

  /// Controls the horizontal scroll position, which counts from the start
  /// edge: from the right in a right-to-left grid. The grid makes its own
  /// when this is `null`.
  final ScrollController? horizontalController;

  @override
  State<LvDataGrid<R>> createState() => _LvDataGridState<R>();
}

class _LvDataGridState<R> extends State<LvDataGrid<R>> {
  /// The cells' text settings from the last build, kept while they stay
  /// the same so cells keep their paragraphs' styles.
  _CellStyles? _cellStyles;

  /// Wraps [build] so every child but a text cell has a [RepaintBoundary],
  /// as [TwoDimensionalChildBuilderDelegate.addRepaintBoundaries] would
  /// give it. Text cells are many and small, and repaint only with the
  /// grid.
  static TwoDimensionalIndexedWidgetBuilder _layered(
    TwoDimensionalIndexedWidgetBuilder build,
  ) => (BuildContext context, ChildVicinity vicinity) {
    final Widget? child = build(context, vicinity);
    if (child == null ||
        child is _CellBox ||
        child is Semantics && child.child is _CellBox) {
      return child;
    }
    return RepaintBoundary(child: child);
  };

  ScrollController? _ownVertical;
  ScrollController? _ownHorizontal;
  LvGridController? _ownController;
  final _GridAnchor _anchor = _GridAnchor();
  final _RowHeights _heights = _RowHeights();

  /// What the measured heights depend on besides the data, as last built.
  Object? _measuredFor;

  final FocusNode _focusNode = FocusNode(debugLabel: 'LvDataGrid');

  /// The data row with keyboard focus, -1 for the header, or `null` before
  /// the grid has had focus.
  int? _focusRow;

  /// The group whose header row has keyboard focus, in place of
  /// [_focusRow].
  _GroupKey? _focusGroup;
  int _focusColumn = 0;

  /// The data row a Shift selection reaches back to.
  int? _rangeAnchor;

  /// Whether the focus ring shows: the grid has focus, from the keyboard.
  bool _ringShown = false;

  // The display position of each data row, for the order it was made from.
  Int32List? _reverseFor;
  Int32List? _reverse;

  // The display position of each group's header row, made with _reverse.
  Int32List? _headerPositions;

  /// While sorted or filtered: the data row shown at each position.
  Int32List? _order;

  /// How many data rows there were when [_order] was made, kept up to date
  /// as rows come and go.
  int _orderRows = 0;

  /// How many sorts, filters and groupings have arrived, for
  /// [_RenderGrid.newOrders].
  int _newOrders = 0;

  /// The sort and the filters [_order] was, or is being, computed for.
  LvGridSort? _appliedSort;
  int _appliedFilters = 0;
  int _appliedCollapse = 0;

  /// While grouped: the groups [_order] shows, and whether rows have come
  /// or gone since they were made.
  _Groups? _groups;
  bool _groupsStale = false;

  /// Counts sorts and filters started, so a late result is dropped.
  int _generation = 0;
  bool _refreshScheduled = false;

  /// Refreshes under way, and the exports waiting for them to finish.
  int _refreshing = 0;
  final List<Completer<void>> _orderWaiters = <Completer<void>>[];

  /// Counts rows inserted, removed and reset, so an export can tell.
  int _shapeVersion = 0;

  /// The rows of the page shown, and what they were cut from: the order of
  /// every row shown (`null` for all rows in the data's own), its length,
  /// the page and its size.
  Int32List? _pageRows;
  Int32List? _pageOf;

  /// The page size and page the controller asked for when last heard.
  int? _seenPageSize;
  int _seenPage = 0;
  int _pageTotal = -1;
  int _pageAt = -1;
  int _pageSize = -1;

  final _GridLink _link = _GridLink();

  /// The columns as shown, and what they were worked out from.
  _ColumnView<R>? _view;
  List<LvGridColumn<R, Object?>>? _viewOf;
  LvGridController? _viewController;
  int _viewVersion = -1;
  int _viewPinned = -1;

  /// The column being resized by its header's edge: its width when the
  /// drag began, and how far the drag has gone since.
  String? _resizing;
  double _resizeFrom = 0;
  double _resizeBy = 0;

  /// The column or group being dragged to another place, and the edge
  /// between columns it would go to.
  _Block? _moving;
  int? _dropEdge;
  List<LvGridHeaderGroup>? _viewGroups;

  /// The cell being edited.
  _Edit? _edit;

  /// The data row and column of the last tap on an editable cell, while a
  /// second tap there would make a double tap.
  (int, String)? _lastTap;
  Timer? _tapTimer;

  ScrollController get _vertical =>
      widget.verticalController ?? (_ownVertical ??= ScrollController());
  ScrollController get _horizontal =>
      widget.horizontalController ?? (_ownHorizontal ??= ScrollController());
  LvGridController get _controller =>
      widget.controller ?? (_ownController ??= LvGridController());

  int get _rowCount => widget.rows?.length ?? widget.rowCount!;

  @override
  void initState() {
    super.initState();
    _controller
      ..addListener(_onControllerChanged)
      .._grid = this;
    _seenPageSize = _controller._pageSize;
    _seenPage = _controller._page;
    if (_reordered) _scheduleRefresh();
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void didUpdateWidget(LvDataGrid<R> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final LvGridController? old = oldWidget.controller ?? _ownController;
      old?.removeListener(_onControllerChanged);
      if (identical(old?._grid, this)) old!._grid = null;
      if (widget.controller != null) {
        _ownController?.dispose();
        _ownController = null;
      }
      _controller
        ..addListener(_onControllerChanged)
        .._grid = this;
      _scheduleRefresh();
    } else if (_reordered &&
        (!identical(oldWidget.rows, widget.rows) ||
            oldWidget.rowCount != widget.rowCount ||
            !listEquals(_orderShape(oldWidget), _orderShape(widget)))) {
      // New data, or columns that read it otherwise: sort and filter again.
      _fitOrder();
      _scheduleRefresh();
    }
    if (widget.rowSizing == LvGridRowSizing.content &&
        (oldWidget.rowSizing != widget.rowSizing ||
            !identical(oldWidget.rows, widget.rows) ||
            !identical(oldWidget.cellValue, widget.cellValue) ||
            !listEquals(_columnShape(oldWidget), _columnShape(widget)))) {
      _heights.forgetAll();
    }
    // Fewer rows, without a word to the controller: an edit past the end
    // has lost its row.
    final _Edit? edit = _edit;
    if (edit != null && edit.row >= _rowCount) {
      _edit = null;
      WidgetsBinding.instance.addPostFrameCallback(
        (Duration _) => edit.dispose(),
      );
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
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    _tapTimer?.cancel();
    _edit?.dispose();
    _focusNode.dispose();
    _controller.removeListener(_onControllerChanged);
    if (identical(_controller._grid, this)) _controller._grid = null;
    // Waiting exports find the grid gone.
    for (final Completer<void> waiting in _orderWaiters) {
      waiting.complete();
    }
    _orderWaiters.clear();
    _ownController?.dispose();
    _ownVertical?.dispose();
    _ownHorizontal?.dispose();
    super.dispose();
  }

  /// What of the columns decides how tall their cells are.
  static List<Object?> _columnShape<T>(LvDataGrid<T> grid) => <Object?>[
    for (final LvGridColumn<T, Object?> c in grid.columns) ...<Object?>[
      c.id,
      c.width,
      c.maxLines,
      c.sizesRow,
    ],
  ];

  void _onControllerChanged() {
    final List<_RowChange> changes = _controller._takePending();
    for (final _RowChange change in changes) {
      if (change.kind != _ChangeKind.change) _shapeVersion++;
      _focusRow = _shiftRow(_focusRow, change);
      _rangeAnchor = _shiftRow(_rangeAnchor, change);
      final _Edit? edit = _edit;
      if (edit == null) continue;
      // An edit ends with its row.
      if (change.kind == _ChangeKind.reset ||
          (change.kind == _ChangeKind.remove &&
              edit.row >= change.index &&
              edit.row < change.index + change.count)) {
        _cancelEdit(refocus: edit.focus.hasFocus);
      } else {
        edit.row = _shiftRow(edit.row, change)!;
      }
    }
    if (widget.rowSizing == LvGridRowSizing.content) {
      for (final _RowChange change in changes) {
        switch (change.kind) {
          case _ChangeKind.insert:
            _heights.rowsInserted(change.index, change.count);
          case _ChangeKind.remove:
            _heights.rowsRemoved(change.index, change.count);
          case _ChangeKind.change:
            _heights.forget(change.index);
          case _ChangeKind.reset:
            _heights.forgetAll();
        }
      }
    }
    if (changes.isNotEmpty) {
      if (_reordered || _order != null) {
        // Keep the order in step with the data until the new one arrives.
        // After a reset the old order stays, fitted to the new row count,
        // so the grid doesn't flash every row in the data's own order.
        final Int32List? order = _order;
        if (order != null) {
          _order = changes.fold<Int32List>(order, _patchOrder);
          _groupsStale = true;
          for (final _RowChange change in changes) {
            _orderRows += switch (change.kind) {
              _ChangeKind.insert => change.count,
              _ChangeKind.remove => -change.count,
              _ChangeKind.change || _ChangeKind.reset => 0,
            };
          }
          _fitOrder();
        }
        _scheduleRefresh();
      } else {
        _keepFirstRow(changes);
      }
    }
    if (_controller.sort != _appliedSort ||
        _controller._filterVersion != _appliedFilters) {
      _scheduleRefresh();
    }
    final LvGridController controller = _controller;
    if (controller._pageSize != _seenPageSize ||
        controller._page != _seenPage) {
      // Another page starts at its top.
      _seenPageSize = controller._pageSize;
      _seenPage = controller._page;
      if (_vertical.hasClients) _vertical.jumpTo(0);
    }
    if (_controller._collapseVersion != _appliedCollapse) {
      _appliedCollapse = _controller._collapseVersion;
      final _Groups? groups = _groups;
      if (groups != null && !_groupsStale) {
        // Collapsing and expanding need no regrouping.
        _order = groups.display(
          _controller._collapsedByDefault,
          _controller._toggled,
        );
        _focusOntoHeader(groups);
      } else if (_controller._groupedBy != null) {
        _scheduleRefresh();
      }
    }
    setState(() {});
  }

  /// When the row with focus is in a group that collapsed, focus goes to
  /// the group's header row.
  void _focusOntoHeader(_Groups groups) {
    final int? row = _focusRow;
    if (_focusGroup != null || row == null || row < 0) return;
    final int at = groups.rows.indexOf(row);
    if (at < 0) return;
    int lo = 0;
    int hi = groups.length - 1;
    while (lo < hi) {
      final int mid = (lo + hi + 1) >> 1;
      if (groups.starts[mid] <= at) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    final Object? value = groups.valueOf(lo);
    if (_controller.isGroupCollapsed(value)) _focusGroup = _GroupKey(value);
  }

  /// Where data row [row] is after [change]. When it is removed, the row
  /// that takes its place takes over.
  static int? _shiftRow(int? row, _RowChange change) {
    if (row == null || row < 0) return row;
    switch (change.kind) {
      case _ChangeKind.insert:
        return row >= change.index ? row + change.count : row;
      case _ChangeKind.remove:
        if (row >= change.index + change.count) return row - change.count;
        return math.min(row, change.index);
      case _ChangeKind.change || _ChangeKind.reset:
        return row;
    }
  }

  /// Layout keeps the first row on screen in place when rows are inserted
  /// or removed above it.
  void _keepFirstRow(List<_RowChange> changes) {
    _anchor.pending.addAll(changes);
  }

  /// What sorting and filtering depend on in the columns, besides their
  /// value functions, which apps often make anew on every build.
  static List<Object?> _orderShape<T>(LvDataGrid<T> grid) => <Object?>[
    for (final LvGridColumn<T, Object?> c in grid.columns) ...<Object?>[
      c.id,
      c._searchable,
      c.formatter,
      c.sortable,
    ],
  ];

  /// Whether rows are sorted or filtered, so the grid shows them through
  /// an order.
  bool get _reordered =>
      _controller.sort != null ||
      _controller._filtering ||
      _controller._groupedBy != null;

  /// Brings [_order] to the current row count when rows came or went
  /// without a word of which: rows past the end drop out, and new rows go
  /// to the end until the new order arrives.
  void _fitOrder() {
    final Int32List? order = _order;
    final int rows = _rowCount;
    if (order == null || _orderRows == rows) return;
    final Int32List fitted = Int32List(
      order.length + math.max(0, rows - _orderRows),
    );
    int n = 0;
    for (int i = 0; i < order.length; i++) {
      if (order[i] < rows) fitted[n++] = order[i];
    }
    for (int row = _orderRows; row < rows; row++) {
      fitted[n++] = row;
    }
    _order = n == fitted.length ? fitted : fitted.sublist(0, n);
    _orderRows = rows;
  }

  /// Sorts and filters again after the current event, once however many
  /// changes came. Work already under way is dropped.
  void _scheduleRefresh() {
    _generation++;
    if (_refreshScheduled) return;
    _refreshScheduled = true;
    scheduleMicrotask(() {
      _refreshScheduled = false;
      if (mounted) unawaited(_refresh());
    });
  }

  /// Reads the value of [column] in a data row.
  Object? Function(int row) _reader(int column) {
    final List<R>? rows = widget.rows;
    final LvGridColumn<R, Object?> col = widget.columns[column];
    final LvGridCellValue? cellValue = widget.cellValue;
    return rows != null
        ? (int row) => col._valueOf(rows[row])
        : (int row) => cellValue!(row, column);
  }

  /// Runs [_refreshOrder], then wakes the exports waiting for the order.
  Future<void> _refresh() async {
    _refreshing++;
    try {
      await _refreshOrder();
    } finally {
      _refreshing--;
      _wakeExports();
    }
  }

  /// Whether a sort, filter or grouping is scheduled or under way.
  bool get _ordering => _refreshScheduled || _refreshing > 0;

  /// Wakes the exports waiting for the order, once it is settled.
  void _wakeExports() {
    if (_orderWaiters.isEmpty || (mounted && _ordering)) return;
    final List<Completer<void>> waiting = List<Completer<void>>.of(
      _orderWaiters,
    );
    _orderWaiters.clear();
    for (final Completer<void> done in waiting) {
      done.complete();
    }
  }

  /// Completes once the rows are shown in the order the controller asks
  /// for, or the grid is gone.
  Future<void> _orderReady() async {
    while (mounted && _ordering) {
      final Completer<void> done = Completer<void>();
      _orderWaiters.add(done);
      await done.future;
    }
  }

  /// The rows as shown, as CSV text: see [LvGridController.csv].
  Stream<String> _csv({
    required bool selectedOnly,
    required bool pageOnly,
  }) async* {
    await _orderReady();
    const String gone = 'The grid was disposed during the CSV export.';
    if (!mounted) throw StateError(gone);
    final _ColumnView<R> view = _columnView;
    final int rowCount = _rowCount;
    final int shape = _shapeVersion;
    // Grouped, the groups hold every row that passes, collapsed or not. A
    // page's rows may include group header rows, which are skipped.
    final Int32List? order = pageOnly
        ? _shownOrder
        : _groups?.rows ?? _allOrder;
    yield* _csvChunks<R>(
      columns: view.columns,
      readers: <Object? Function(int row)>[
        for (final int column in view.source) _reader(column),
      ],
      order: order,
      count: order?.length ?? rowCount,
      selected: selectedOnly ? _controller._selected._copy() : null,
      check: () {
        if (!mounted) throw StateError(gone);
        if (_shapeVersion != shape || _rowCount != rowCount) {
          throw StateError(
            'Rows were inserted or removed during the CSV export.',
          );
        }
      },
    );
  }

  /// Filters the rows, then sorts the ones that pass, into a new [_order].
  Future<void> _refreshOrder() async {
    final LvGridController controller = _controller;
    final LvGridSort? sort = controller.sort;
    final int generation = ++_generation;
    _appliedSort = sort;
    _appliedFilters = controller._filterVersion;
    bool cancelled() => !mounted || generation != _generation;
    final List<LvGridColumn<R, Object?>> columns = widget.columns;
    final int rowCount = _rowCount;
    // Every step below shares one clock of slices between frames.
    final _Slices slices = _Slices();

    int columnOf(String id) =>
        columns.indexWhere((LvGridColumn<R, Object?> c) => c.id == id);

    // The data rows that pass, in data order; `null` for all of them.
    Int32List? kept;
    final List<_FilterSpec> filters = <_FilterSpec>[
      for (final MapEntry<String, LvGridFilter> entry
          in controller._filters.entries)
        if (columnOf(entry.key) case final int i when i >= 0)
          _FilterSpec(entry.value, _reader(i), columns[i]._textOf),
    ]..removeWhere((_FilterSpec f) => !f.filters);
    final List<String> terms = controller._terms;
    if (filters.isNotEmpty || terms.isNotEmpty) {
      kept = await _filterRows(
        rowCount: rowCount,
        filters: filters,
        search: <_SearchSpec>[
          for (int i = 0; i < columns.length; i++)
            if (columns[i]._searchable)
              _SearchSpec(_reader(i), columns[i]._textOf),
        ],
        terms: terms,
        cancelled: cancelled,
        slices: slices,
      );
      if (kept == null || cancelled()) return;
    }

    Int32List? order = kept;
    final String? groupId = controller._groupedBy;
    final int groupColumn = groupId == null ? -1 : columnOf(groupId);
    final int column = sort == null ? -1 : columnOf(sort.columnId);
    // Sorted by the group column, the groups take the sort's direction.
    if (column >= 0 && column != groupColumn) {
      final Object? Function(int row) read = _reader(column);
      final Int32List? rows = kept;
      final Int32List? sorted = await _sortOrder(
        rowCount: rows?.length ?? rowCount,
        valueAt: rows == null ? read : (int i) => read(rows[i]),
        ascending: sort!.ascending,
        cancelled: cancelled,
        slices: slices,
        compare: columns[column]._comparator,
      );
      if (sorted == null || cancelled()) return;
      order = rows == null ? sorted : _gather(rows, sorted);
    }

    if (groupColumn >= 0) {
      final _Groups? groups = await _groupRows(
        columnId: groupId!,
        rows: order,
        rowCount: rowCount,
        valueAt: _reader(groupColumn),
        ascending: column != groupColumn || sort!.ascending,
        cancelled: cancelled,
        slices: slices,
        compare: columns[groupColumn]._comparator,
      );
      if (groups == null || cancelled()) return;
      setState(() {
        final _GroupKey? focus = _focusGroup;
        if (focus != null && groups.groupOf(focus.value) == null) {
          // The group with focus is gone: focus goes to the first row.
          _focusGroup = groups.length > 0 ? _GroupKey(groups.valueOf(0)) : null;
          if (groups.length == 0) _focusRow = -1;
        }
        _groups = groups;
        _groupsStale = false;
        _appliedCollapse = controller._collapseVersion;
        _order = groups.display(
          controller._collapsedByDefault,
          controller._toggled,
        );
        _orderRows = rowCount;
        _newOrders++;
      });
      return;
    }
    if (order == null && _order == null && _groups == null) return;
    setState(() {
      if (_focusGroup != null) {
        // The group's header row is gone: focus goes to the first row.
        _focusGroup = null;
        _focusRow = order == null
            ? (rowCount > 0 ? 0 : -1)
            : (order.isEmpty ? -1 : order[0]);
      }
      _groups = null;
      _order = order;
      _orderRows = rowCount;
      _newOrders++;
    });
  }

  /// A tap on a sortable header: ascending, then descending, then none.
  void _toggleSort(String columnId) {
    final LvGridSort? sort = _controller.sort;
    if (sort == null || sort.columnId != columnId) {
      _controller.sortBy(columnId);
    } else if (sort.ascending) {
      _controller.sortBy(columnId, ascending: false);
    } else {
      _controller.clearSort();
    }
  }

  // ---- Focus, keys and selection ----

  void _onHighlightMode(FocusHighlightMode mode) => _updateRing();

  // Like other focusable controls, the ring shows for keyboard users only.
  void _updateRing() {
    final bool shown =
        _focusNode.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    if (shown && _focusRow == null && _focusGroup == null) {
      _setFocus(_shownCount > 0 ? 0 : -1);
      _focusColumn = 0;
    }
    if (shown != _ringShown) setState(() => _ringShown = shown);
  }

  /// The order of every row shown, on every page, or `null` for all of
  /// them in the data's own. An order made for another row count is out of
  /// date.
  Int32List? get _allOrder => _orderRows == _rowCount ? _order : null;

  /// How many rows are shown, on every page; a group's header row counts.
  int get _allCount => _allOrder?.length ?? _rowCount;

  /// How many pages there are, and the page shown: the controller's, or the
  /// last when it asks for one past it.
  (int, int) get _pages {
    final int? size = _controller._pageSize;
    if (size == null) return (1, 0);
    final int count = math.max(1, (_allCount + size - 1) ~/ size);
    return (count, math.min(_controller._page, count - 1));
  }

  /// The order rows are shown in: the page shown, while the controller has
  /// a page size, or `null` for all rows in the data's own.
  Int32List? get _shownOrder {
    final Int32List? all = _allOrder;
    final int? size = _controller._pageSize;
    if (size == null) return all;
    final int total = all?.length ?? _rowCount;
    final int page = _pages.$2;
    if (!identical(all, _pageOf) ||
        total != _pageTotal ||
        page != _pageAt ||
        size != _pageSize) {
      final int start = math.min(total, page * size);
      final int end = math.min(total, start + size);
      // A view, kept until the page changes: what reads the order keeps
      // its work for the same list.
      _pageRows = all == null
          ? Int32List.fromList(<int>[for (int i = start; i < end; i++) i])
          : Int32List.sublistView(all, start, end);
      _pageOf = all;
      _pageTotal = total;
      _pageAt = page;
      _pageSize = size;
    }
    return _pageRows;
  }

  /// How many rows are shown: on the page, while paged.
  int get _shownCount => _shownOrder?.length ?? _rowCount;

  /// The data row at display [position]; `-(g + 1)` for the header row of
  /// group `g`.
  int _rowAt(int position) {
    final Int32List? order = _shownOrder;
    return order == null ? position : order[position];
  }

  /// Puts focus on the row at display [position], -1 for the header.
  void _setFocus(int position) {
    final int row = position < 0 ? -1 : _rowAt(position);
    final _Groups? groups = _groups;
    if (position >= 0 && row < 0 && groups != null) {
      _focusGroup = _GroupKey(groups.valueOf(-row - 1));
    } else {
      _focusGroup = null;
      _focusRow = row;
    }
  }

  /// The display position of the header row of the group of [value], or
  /// -1.
  int _headerPositionOf(Object? value) {
    final int? group = _groups?.groupOf(value);
    if (group == null || _shownOrder == null) return -1;
    _positionOf(0); // brings _headerPositions up to date
    final Int32List? positions = _headerPositions;
    return positions == null || group >= positions.length
        ? -1
        : positions[group];
  }

  /// The display position of data row [row], or -1 when a filter hides it.
  int _positionOf(int row) {
    final Int32List? order = _shownOrder;
    if (order == null) return row;
    if (!identical(order, _reverseFor) || _reverse!.length != _rowCount) {
      final Int32List reverse = Int32List(_rowCount)
        ..fillRange(0, _rowCount, -1);
      final int groups = _groups?.length ?? 0;
      final Int32List headers = Int32List(groups)..fillRange(0, groups, -1);
      for (int i = 0; i < order.length; i++) {
        final int entry = order[i];
        if (entry >= 0) {
          reverse[entry] = i;
        } else if (-entry - 1 < groups) {
          headers[-entry - 1] = i;
        }
      }
      _reverse = reverse;
      _headerPositions = headers;
      _reverseFor = order;
    }
    return row < _reverse!.length ? _reverse![row] : -1;
  }

  /// The display position with focus: -1 for the header, or `null`. When a
  /// filter or a collapsed group hides the row with focus, focus is on the
  /// first row.
  int? get _focusPosition {
    final _GroupKey? group = _focusGroup;
    if (group != null) {
      final int position = _headerPositionOf(group.value);
      if (position >= 0) return position;
      return _shownCount == 0 ? -1 : 0; // the group is gone
    }
    final int? row = _focusRow;
    if (row == null) return null;
    if (row < 0 || _shownCount == 0) return -1;
    return math.max(0, _positionOf(math.min(row, _rowCount - 1)));
  }

  bool get _contentRows => widget.rowSizing == LvGridRowSizing.content;

  /// Top of the row at [position], from the top of the first row.
  double _rowTop(int position) => _contentRows && position <= _heights.count
      ? _heights.offsetOf(position)
      : position * widget.rowHeight;

  double _rowSpan(int position) => _contentRows && position < _heights.count
      ? _heights.heightAt(position)
      : widget.rowHeight;

  double get _rowsTotal => _contentRows && _heights.count == _shownCount
      ? _heights.total
      : _shownCount * widget.rowHeight;

  int _rowAtOffset(double y) {
    if (_shownCount == 0 || y <= 0) return 0;
    if (_contentRows && _heights.count == _shownCount) {
      return _heights.positionAt(y);
    }
    return math.min(_shownCount - 1, (y / widget.rowHeight).floor());
  }

  List<double> get _columnEdges {
    final List<double> edges = <double>[0];
    for (final double width in _columnView.widths) {
      edges.add(edges.last + width);
    }
    return edges;
  }

  int get _pinned => math.min(widget.pinnedColumns, widget.columns.length);

  /// Whether the columns run from the right edge, as the ambient
  /// [Directionality] says.
  bool get _rtl => Directionality.of(context) == TextDirection.rtl;

  /// [dx], a distance from the grid's left edge, as a distance from its
  /// start edge: from the right in a right-to-left grid.
  double _fromStart(double dx) {
    if (!_rtl) return dx;
    final RenderObject? box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.width - dx : dx;
  }

  /// A step of [by] columns or pixels to the right on screen, as a step
  /// towards the end: to the left in a right-to-left grid, the end there.
  T _onScreen<T extends num>(T by) => _rtl ? -by as T : by;

  /// How many rows the grid froze, and their height, as last laid out.
  int get _frozenCount => _link.grid?.frozenCount ?? 0;

  /// The height of the whole header: a row for the columns, and one for
  /// each level of groups.
  double get _headerExtent =>
      widget.headerHeight * (1 + _columnView.header.depth);
  double get _frozenExtent => _link.grid?.frozenExtent ?? 0;

  /// The columns as shown: in the order [LvGridController.columnOrder]
  /// gives them, on their side of the pinned columns, and as wide as
  /// [LvGridController.columnWidths] makes them. Worked out again only
  /// when one of those changes.
  _ColumnView<R> get _columnView {
    final List<LvGridColumn<R, Object?>> all = widget.columns;
    final LvGridController controller = _controller;
    final int pinned = _pinned;
    final _ColumnView<R>? old = _view;
    if (old != null &&
        identical(all, _viewOf) &&
        identical(controller, _viewController) &&
        controller._columnVersion == _viewVersion &&
        pinned == _viewPinned &&
        identical(widget.headerGroups, _viewGroups)) {
      return old;
    }
    List<int> source = List<int>.generate(all.length, (int i) => i);
    final List<String>? order = controller._columnOrder;
    if (order != null) {
      final Map<String, int> rank = <String, int>{};
      for (int i = 0; i < order.length; i++) {
        rank.putIfAbsent(order[i], () => i);
      }
      // Columns the order leaves out keep their place after the others.
      int key(int i) => rank[all[i].id] ?? order.length + i;
      int byKey(int a, int b) => key(a).compareTo(key(b));
      source = <int>[
        ...source.sublist(0, pinned)..sort(byKey),
        ...source.sublist(pinned)..sort(byKey),
      ];
    }
    final Map<String, double> set = controller._widths;
    final _ColumnView<R> view = _ColumnView<R>(
      <LvGridColumn<R, Object?>>[for (final int i in source) all[i]],
      source,
      <double>[for (final int i in source) all[i]._widthFrom(set[all[i].id])],
      _HeaderLayout.of(
        <String>[for (final int i in source) all[i].id],
        pinned,
        widget.headerGroups,
      ),
    );
    if (old != null) {
      // Focus stays on its column, wherever the column went.
      final int focused = _focusColumn.clamp(0, old.columns.length - 1);
      if (old.columns.isNotEmpty) {
        final String id = old.columns[focused].id;
        final int now = view.columns.indexWhere(
          (LvGridColumn<R, Object?> c) => c.id == id,
        );
        if (now >= 0) _focusColumn = now;
      }
      // Cells laid out to other widths may wrap to other heights.
      if (widget.rowSizing == LvGridRowSizing.content &&
          !mapEquals(old.sizingWidths, view.sizingWidths)) {
        _heights.forgetAll();
      }
    }
    _view = view;
    _viewOf = all;
    _viewController = controller;
    _viewVersion = controller._columnVersion;
    _viewPinned = pinned;
    _viewGroups = widget.headerGroups;
    return view;
  }

  /// Where the edge [edge] between columns of the view is on screen, from
  /// the grid's start edge; [pinned] when it is measured among the pinned
  /// columns, which don't scroll.
  double _edgeOnScreen(int edge, {required bool pinned}) {
    final List<double> edges = _columnEdges;
    if (pinned || !_horizontal.hasClients) return edges[edge];
    return edges[edge] - _horizontal.position.pixels;
  }

  void _startResize(int column) {
    final _ColumnView<R> view = _columnView;
    _resizing = view.columns[column].id;
    _resizeFrom = view.widths[column];
    _resizeBy = 0;
  }

  void _resize(int column, double delta) {
    final String? id = _resizing;
    if (id == null) return;
    _resizeBy += delta;
    final LvGridColumn<R, Object?> c = _columnView.columns[column];
    if (c.id != id) return;
    _controller.setColumnWidth(
      id,
      (_resizeFrom + _resizeBy).clamp(c.minWidth, c.maxWidth),
    );
  }

  void _endResize() => _resizing = null;

  /// Makes [column], a place in the view, as wide as its header and its
  /// widest cell on screen want.
  void _fit(int column) {
    final _RenderGrid? grid = _link.grid;
    if (grid == null || !grid.hasSize) return;
    final LvGridColumn<R, Object?> c = _columnView.columns[column];
    final double wanted = grid.fitWidth(column);
    if (wanted <= 0) return;
    _controller.setColumnWidth(
      c.id,
      wanted.ceilToDouble().clamp(c.minWidth, c.maxWidth),
    );
  }

  /// Makes the column at [column], a place in the view, [by] pixels wider.
  void _resizeColumn(int column, double by) {
    final _ColumnView<R> view = _columnView;
    final LvGridColumn<R, Object?> c = view.columns[column];
    if (!c.resizable) return;
    _controller.setColumnWidth(
      c.id,
      (view.widths[column] + by).clamp(c.minWidth, c.maxWidth),
    );
  }

  /// Resizes the column with focus by [by] pixels, as a key moves its end
  /// edge to the right on screen: in a right-to-left grid, that edge is on
  /// the left, and moving it right narrows the column.
  void _resizeFocused(double by) {
    final int count = _columnView.columns.length;
    if (count == 0) return;
    _resizeColumn(_focusColumn.clamp(0, count - 1), _onScreen(by));
  }

  /// The places in the view on [column]'s side of the pinned columns.
  (int, int) _sideOf(int column) {
    final int pinned = _pinned;
    return column < pinned
        ? (0, pinned - 1)
        : (pinned, _columnView.columns.length - 1);
  }

  /// The column at [place] as a block that moves.
  _Block _blockOf(int place) =>
      (first: place, last: place, level: _columnView.header.levelOf(place));

  /// A group's header as a block that moves.
  _Block _blockOfSpan(_HeaderSpan span) =>
      (first: span.first, last: span.last, level: span.level);

  /// Whether every column of [block] can move.
  bool _movable(_Block block) {
    final List<LvGridColumn<R, Object?>> columns = _columnView.columns;
    for (int c = block.first; c <= block.last; c++) {
      if (!columns[c].reorderable) return false;
    }
    return true;
  }

  /// The edges between columns that [block] can move to: between it and
  /// its siblings, within its group, on its side of the pinned columns.
  List<int> _dropEdges(_Block block) {
    final _HeaderLayout header = _columnView.header;
    final (int sideLo, int sideHi) = _sideOf(block.first);
    int lo = sideLo;
    int hi = sideHi;
    if (block.level > 0) {
      // The run of the group the block is in.
      lo = block.first;
      hi = block.last;
      while (lo > sideLo && header.splits(lo, block.level - 1)) {
        lo--;
      }
      while (hi < sideHi && header.splits(hi + 1, block.level - 1)) {
        hi++;
      }
    }
    return <int>[
      for (int edge = lo; edge <= hi + 1; edge++)
        if (edge == lo || edge == hi + 1 || !header.splits(edge, block.level))
          edge,
    ];
  }

  /// Where [block] goes one step to the start and to the end, past its
  /// sibling there; `null` where it can't go.
  (int?, int?) _stepsOf(_Block block) {
    if (!_movable(block)) return (null, null);
    int? before;
    int? after;
    for (final int edge in _dropEdges(block)) {
      if (edge < block.first) before = edge;
      if (edge > block.last + 1 && after == null) after = edge;
    }
    return (before, after);
  }

  /// Moves [block] to [edge], an edge between the view's columns.
  void _moveBlock(_Block block, int edge) {
    if (edge >= block.first && edge <= block.last + 1) return;
    if (!_movable(block)) return;
    final List<String> ids = <String>[
      for (final LvGridColumn<R, Object?> c in _columnView.columns) c.id,
    ];
    final List<String> moved = ids.sublist(block.first, block.last + 1);
    ids.removeRange(block.first, block.last + 1);
    ids.insertAll(edge > block.last ? edge - moved.length : edge, moved);
    _controller.columnOrder = ids;
  }

  void _moveFocused(int by) {
    final int count = _columnView.columns.length;
    if (count == 0) return;
    final _Block block = _blockOf(_focusColumn.clamp(0, count - 1));
    final (int? before, int? after) = _stepsOf(block);
    final int? to = _onScreen(by) < 0 ? before : after;
    if (to != null) _moveBlock(block, to);
    // Working the view out again moves focus with its column.
    _columnView;
    _reveal(-1, _focusColumn);
  }

  void _startMove(_Block block, Offset global) {
    if (!_movable(block)) return;
    _moving = block;
    _move(global);
  }

  /// Follows a dragged header: of the edges the column or group can go
  /// to, the one nearest the pointer.
  void _move(Offset global) {
    final _Block? block = _moving;
    final RenderObject? box = context.findRenderObject();
    if (block == null || box is! RenderBox || !box.hasSize) return;
    final double x = _fromStart(box.globalToLocal(global).dx);
    final List<double> edges = _columnEdges;
    final int pinned = _pinned;
    final bool inPinned = block.first < pinned;
    final double into = inPinned || !_horizontal.hasClients
        ? x
        : math.max(x, edges[pinned]) + _horizontal.position.pixels;
    int? nearest;
    double distance = double.infinity;
    for (final int edge in _dropEdges(block)) {
      final double d = (edges[edge] - into).abs();
      if (d < distance) {
        distance = d;
        nearest = edge;
      }
    }
    if (nearest != _dropEdge) setState(() => _dropEdge = nearest);
  }

  void _endMove() {
    final _Block? block = _moving;
    final int? edge = _dropEdge;
    setState(() {
      _moving = null;
      _dropEdge = null;
    });
    if (block == null || edge == null) return;
    _moveBlock(block, edge);
  }

  void _cancelMove() {
    if (_moving == null && _dropEdge == null) return;
    setState(() {
      _moving = null;
      _dropEdge = null;
    });
  }

  /// Scrolls so the cell at [position] and [column] is in view; -1 is the
  /// header, which always is, as are the frozen rows. Other rows come into
  /// view below the frozen ones.
  void _reveal(int position, int column, {bool again = true}) {
    if (position >= _frozenCount && _vertical.hasClients) {
      final ScrollPosition v = _vertical.position;
      final double body = math.max(0.0, v.viewportDimension - _headerExtent);
      final double top = _rowTop(position);
      final double hi = top - _frozenExtent;
      final double lo = top + _rowSpan(position) - body;
      double target = v.pixels;
      if (target > hi) {
        target = hi;
      } else if (target < lo) {
        target = math.min(lo, hi);
      }
      target = target.clamp(0.0, math.max(0.0, _rowsTotal - body));
      if (target != v.pixels) v.jumpTo(target);
    }
    final int pinned = _pinned;
    if (column >= pinned && _horizontal.hasClients) {
      final ScrollPosition h = _horizontal.position;
      final List<double> edges = _columnEdges;
      final double hi = edges[column] - edges[pinned];
      final double lo = edges[column + 1] - h.viewportDimension;
      double target = h.pixels;
      if (target > hi) {
        target = hi;
      } else if (target < lo) {
        target = math.min(lo, hi);
      }
      target = target.clamp(0.0, math.max(0.0, h.maxScrollExtent));
      if (target != h.pixels) h.jumpTo(target);
    }
    // A content-sized row measured for the first time may grow: look again
    // once it has been laid out.
    if (again && _contentRows && position >= 0) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted && _focusPosition == position) {
          _reveal(position, column, again: false);
        }
      });
    }
  }

  /// Moves focus to [position] (-1 for the header) and [column].
  void _focusAt(int position, int column, {bool extend = false}) {
    final int columns = widget.columns.length;
    if (columns == 0) return;
    final int shown = _shownCount;
    final int lowest = widget.headerHeight > 0 || shown == 0 ? -1 : 0;
    position = position.clamp(lowest, shown - 1);
    column = column.clamp(0, columns - 1);
    setState(() {
      _setFocus(position);
      _focusColumn = column;
    });
    if (extend && position >= 0) _extendTo(position);
    // A group's header row doesn't scroll sideways.
    _reveal(position, _focusGroup == null ? column : -1);
  }

  /// Arrow keys move focus on screen: Right goes towards the end in a
  /// left-to-right grid and towards the start in a right-to-left one.
  void _onMove(_MoveIntent intent) {
    final int? position = _focusPosition;
    if (position == null) return _focusAt(0, 0);
    final int columns = _onScreen(intent.columns);
    final _GroupKey? group = _focusGroup;
    if (group != null && intent.rows == 0) {
      // Towards the start collapses a group, towards the end expands it,
      // as its chevron points: Left and Right, mirrored from right to left.
      _controller.setGroupCollapsed(group.value, columns < 0);
      return;
    }
    _focusAt(
      position + intent.rows,
      _focusColumn + columns,
      extend: intent.extend,
    );
  }

  void _onPage(_PageIntent intent) {
    final int position = math.max(0, _focusPosition ?? 0);
    // A page is the height of the rows that scroll.
    final double body = _vertical.hasClients
        ? math.max(
            0.0,
            _vertical.position.viewportDimension -
                _headerExtent -
                _frozenExtent,
          )
        : 0;
    final double y = _rowTop(position) + intent.pages * body;
    int target = _rowAtOffset(y);
    if (target == position) target += intent.pages.sign;
    _focusAt(target, _focusColumn);
  }

  void _onEdge(_EdgeIntent intent) {
    final int position = _focusPosition ?? 0;
    final int last = widget.columns.length - 1;
    switch (intent.edge) {
      case _Edge.rowStart:
        _focusAt(position, 0);
      case _Edge.rowEnd:
        _focusAt(position, last);
      case _Edge.gridStart:
        _focusAt(0, 0);
      case _Edge.gridEnd:
        _focusAt(_shownCount - 1, last);
    }
  }

  void _onSelect(_SelectIntent intent) {
    final int? position = _focusPosition;
    if (position == null) return;
    if (position < 0) return _sortByFocused();
    if (_focusGroup != null) return _toggleFocusedGroup();
    final LvGridSelectionBehavior? selection = widget.selection;
    if (selection == null) return;
    final int row = _rowAt(position);
    if (selection.mode == LvGridSelectionMode.single) {
      _controller.selectRows(<int>[row]);
    } else {
      _controller.setSelected(row, !_controller.isSelected(row));
    }
    _rangeAnchor = row;
  }

  void _toggleFocusedGroup() {
    final _GroupKey? group = _focusGroup;
    if (group == null) return;
    _controller.setGroupCollapsed(
      group.value,
      !_controller.isGroupCollapsed(group.value),
    );
  }

  void _sortByFocused() {
    final List<LvGridColumn<R, Object?>> columns = _columnView.columns;
    if (columns.isEmpty) return;
    final LvGridColumn<R, Object?> column =
        columns[_focusColumn.clamp(0, columns.length - 1)];
    if (column.sortable) _toggleSort(column.id);
  }

  /// Selects the rows from the Shift anchor to [position], in the order
  /// they are shown.
  void _extendTo(int position) {
    final LvGridSelectionBehavior? selection = widget.selection;
    if (selection == null) return;
    final int row = _rowAt(position);
    if (selection.mode == LvGridSelectionMode.single) {
      if (row < 0) return; // a group's header row
      _controller.selectRows(<int>[row]);
      _rangeAnchor = row;
      return;
    }
    if (row < 0 && _rangeAnchor == null) return;
    final int anchor = _rangeAnchor ?? row;
    _rangeAnchor = anchor;
    int from = _positionOf(math.min(anchor, _rowCount - 1));
    if (from < 0) from = position; // a filter hides the anchor
    final int start = math.min(from, position);
    final int end = math.max(from, position);
    if (_shownOrder == null) {
      _controller.selectRange(start, end + 1);
    } else {
      _controller.selectRows(<int>[
        for (int p = start; p <= end; p++)
          if (_rowAt(p) >= 0) _rowAt(p),
      ]);
    }
  }

  /// The display position and column under [local], a point in the grid,
  /// or `null` over the header or past the rows and columns.
  (int, int)? _cellAt(Offset local) {
    if (!_vertical.hasClients || !_horizontal.hasClients) return null;
    final double header = _headerExtent;
    if (local.dy < header || _shownCount == 0) return null;
    // The frozen rows don't scroll.
    final double below = local.dy - header;
    final double y = below < _frozenExtent
        ? below
        : below + _vertical.position.pixels;
    if (y >= _rowsTotal) return null;
    final List<double> edges = _columnEdges;
    final int pinned = _pinned;
    final double dx = _fromStart(local.dx);
    final double x = dx < edges[pinned] ? dx : dx + _horizontal.position.pixels;
    if (x < 0 || x >= edges.last) return null;
    int column = 0;
    while (column < edges.length - 2 && edges[column + 1] <= x) {
      column++;
    }
    return (_rowAtOffset(y), column);
  }

  void _onTapUp(TapUpDetails details) {
    final (int, int)? cell = _cellAt(details.localPosition);
    final _Edit? edit = _edit;
    if (edit != null) {
      // A tap elsewhere commits the open edit first. One that is not
      // accepted keeps the editor open.
      final bool onEdit =
          cell != null &&
          _rowAt(cell.$1) == edit.row &&
          _columnView.columns[cell.$2].id == edit.columnId;
      if (onEdit || !_commitEdit()) return _resumeEdit();
    }
    if (cell == null) return;
    final (int position, int column) = cell;
    final int row = _rowAt(position);
    final String id = _columnView.columns[column].id;
    final bool second = row >= 0 && _lastTap == (row, id);
    _tapTimer?.cancel();
    _lastTap = null;
    // A second tap on the cell edits it.
    if (second && _startEdit(position, column)) return;
    if (row >= 0 && _columnView.editable[column]) {
      _lastTap = (row, id);
      _tapTimer = Timer(kDoubleTapTimeout, () => _lastTap = null);
    }
    _focusNode.requestFocus();
    setState(() {
      _setFocus(position);
      _focusColumn = column;
    });
    if (_focusGroup != null) return _toggleFocusedGroup();
    final LvGridSelectionBehavior? selection = widget.selection;
    if (selection == null) return;
    final HardwareKeyboard keys = HardwareKeyboard.instance;
    if (selection.mode == LvGridSelectionMode.single) {
      _controller.selectRows(<int>[row]);
      _rangeAnchor = row;
    } else if (keys.isShiftPressed && _rangeAnchor != null) {
      _extendTo(position);
    } else if (keys.isControlPressed ||
        keys.isMetaPressed ||
        details.kind == PointerDeviceKind.touch) {
      _controller.setSelected(row, !_controller.isSelected(row));
      _rangeAnchor = row;
    } else {
      _controller.selectRows(<int>[row]);
      _rangeAnchor = row;
    }
  }

  /// The place of the column with [id] in the view, or -1.
  int _placeOf(String id) => _columnView.columns.indexWhere(
    (LvGridColumn<R, Object?> c) => c.id == id,
  );

  /// Whether the cell with keyboard focus is in an editable column.
  bool get _focusEditable {
    final int? position = _focusPosition;
    final _ColumnView<R> view = _columnView;
    if (position == null || position < 0 || _focusGroup != null) return false;
    if (view.columns.isEmpty) return false;
    return view.editable[_focusColumn.clamp(0, view.columns.length - 1)];
  }

  /// Starts editing the cell at display [position] and place [place], with
  /// [typed] in place of its value. False when the cell is not editable, or
  /// an open edit was not accepted.
  bool _startEdit(int position, int place, {String? typed}) {
    if (_edit != null && !_commitEdit(refocus: false)) {
      _resumeEdit();
      return false;
    }
    final _ColumnView<R> view = _columnView;
    if (position < 0 ||
        position >= _shownCount ||
        place < 0 ||
        place >= view.columns.length ||
        !view.editable[place]) {
      return false;
    }
    final int row = _rowAt(position);
    if (row < 0) return false; // a group's header row
    final LvGridColumn<R, Object?> column = view.columns[place];
    if (typed != null && column._editorKind == _EditorKind.check) return false;
    final List<R>? rows = widget.rows;
    final Object? value = rows != null
        ? column._valueOf(rows[row])
        : widget.cellValue!(row, view.source[place]);
    final _Edit edit = column._openEdit(row, value, typed: typed)
      ..onCommit = (() => _commitEdit())
      ..onCancel = _cancelEdit;
    edit.focus.addListener(() => _onEditorFocus(edit));
    _tapTimer?.cancel();
    _lastTap = null;
    setState(() {
      _edit = edit;
      _setFocus(position);
      _focusColumn = place;
    });
    _reveal(position, place);
    return true;
  }

  /// Shows the open edit, and gives its editor focus.
  void _resumeEdit() {
    final _Edit? edit = _edit;
    if (edit == null) return;
    edit
      ..wantsFocus = true
      ..focus.requestFocus();
    final int position = _positionOf(edit.row);
    final int place = _placeOf(edit.columnId);
    if (position >= 0 && place >= 0) _reveal(position, place);
  }

  /// Starts editing data row [row]'s cell in the column with [id].
  void _startEditOf(int row, String id) {
    final int position = _positionOf(row);
    final int place = _placeOf(id);
    if (position >= 0 && place >= 0) _startEdit(position, place);
  }

  void _editFocused() {
    final int? position = _focusPosition;
    final int count = _columnView.columns.length;
    if (position == null || count == 0) return;
    _startEdit(position, _focusColumn.clamp(0, count - 1));
  }

  /// Commits the open edit, then moves focus [rows] rows down and [columns]
  /// columns along. False when the value was not accepted: the editor stays
  /// open with the message.
  bool _commitEdit({int rows = 0, int columns = 0, bool refocus = true}) {
    final _Edit? edit = _edit;
    if (edit == null) return true;
    final int place = _placeOf(edit.columnId);
    if (place < 0) {
      // The column went.
      _closeEdit(edit, refocus: refocus);
      return true;
    }
    final String? error = _columnView.columns[place]._commit(edit);
    if (error != null) {
      setState(() {
        edit
          ..error = error
          ..rejections += 1;
      });
      return false;
    }
    _closeEdit(edit, refocus: refocus);
    _controller.rowChanged(edit.row);
    final int? position = _focusPosition;
    if (refocus && (rows != 0 || columns != 0) && position != null) {
      _focusAt(math.max(0, position + rows), _focusColumn + columns);
    }
    return true;
  }

  void _cancelEdit({bool refocus = true}) {
    final _Edit? edit = _edit;
    if (edit != null) _closeEdit(edit, refocus: refocus);
  }

  /// Closes [edit]'s editor, and gives focus back to the grid when
  /// [refocus].
  void _closeEdit(_Edit edit, {bool refocus = true}) {
    setState(() => _edit = null);
    if (refocus) _focusNode.requestFocus();
    // The editor leaves the tree with the next frame.
    WidgetsBinding.instance.addPostFrameCallback(
      (Duration _) => edit.dispose(),
    );
  }

  /// Focus leaving the editor commits, and stays where it went.
  void _onEditorFocus(_Edit edit) {
    if (!mounted || edit.focus.hasFocus || !identical(_edit, edit)) return;
    // Another window or app takes focus only for a while.
    final AppLifecycleState? state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    if (!_commitEdit(refocus: false)) edit.wantsFocus = false;
  }

  /// An editor that left the tree, as its cell scrolled out of view,
  /// commits like one that lost focus. Its row may only have moved, which
  /// builds it again in the same frame.
  void _onEditorGone(_Edit edit) {
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted || !identical(_edit, edit) || edit.mounted > 0) return;
      if (!_commitEdit(refocus: false)) edit.wantsFocus = false;
    });
  }

  /// Enter commits and moves down, Tab commits and moves along the row,
  /// with Shift the other way, and Escape cancels.
  KeyEventResult _onEditorKey(KeyEvent event) {
    final _Edit? edit = _edit;
    if (event is! KeyDownEvent || edit == null) return KeyEventResult.ignored;
    // Enter also ends what an input method is composing.
    if (edit.text?.value.composing.isValid ?? false) {
      return KeyEventResult.ignored;
    }
    final bool back = HardwareKeyboard.instance.isShiftPressed;
    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _commitEdit(rows: back ? -1 : 1);
    } else if (key == LogicalKeyboardKey.tab) {
      _commitEdit(columns: back ? -1 : 1);
    } else if (key == LogicalKeyboardKey.escape) {
      _cancelEdit();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// Typing on a cell of an editable column edits it, with the text typed
  /// in place of its value.
  KeyEventResult _onGridKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !node.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final String? character = event.character;
    // Space selects, and control characters are keys such as Enter.
    if (character == null || character.isEmpty || character == ' ') {
      return KeyEventResult.ignored;
    }
    final int code = character.codeUnitAt(0);
    final HardwareKeyboard keys = HardwareKeyboard.instance;
    if (code < 0x20 ||
        code == 0x7F ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        !_focusEditable) {
      return KeyEventResult.ignored;
    }
    final int place = _focusColumn.clamp(0, _columnView.columns.length - 1);
    return _startEdit(_focusPosition!, place, typed: character)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  /// Where the line showing a dragged column's new place goes, from the
  /// grid's start edge, or `null` while no column is dragged.
  double? get _dropX {
    final _Block? block = _moving;
    final int? edge = _dropEdge;
    if (block == null || edge == null) return null;
    final bool pinned = block.first < _pinned;
    final double x = _edgeOnScreen(edge, pinned: pinned);
    // The scrolling columns' first edge is where the pinned ones end.
    return pinned ? x : math.max(x, _columnEdges[_pinned]);
  }

  /// What a screen reader can do on the header of the column at [place].
  /// Left and right are on screen: towards the end is left in a
  /// right-to-left grid.
  Map<CustomSemanticsAction, VoidCallback> _headerActions(
    int place,
    LvGridColumn<R, Object?> column,
  ) {
    final _Block block = _blockOf(place);
    final (int? before, int? after) = _stepsOf(block);
    final (int? left, int? right) = _rtl ? (after, before) : (before, after);
    return <CustomSemanticsAction, VoidCallback>{
      if (left != null) _moveLeftAction: () => _moveBlock(block, left),
      if (right != null) _moveRightAction: () => _moveBlock(block, right),
      if (column.resizable) ...<CustomSemanticsAction, VoidCallback>{
        _widenAction: () => _resizeColumn(place, _resizeStep),
        _narrowAction: () => _resizeColumn(place, -_resizeStep),
        _fitAction: () => _fit(place),
      },
    };
  }

  /// What a screen reader can do on a group's header, left and right on
  /// screen.
  Map<CustomSemanticsAction, VoidCallback> _groupActions(_Block block) {
    final (int? before, int? after) = _stepsOf(block);
    final (int? left, int? right) = _rtl ? (after, before) : (before, after);
    return <CustomSemanticsAction, VoidCallback>{
      if (left != null) _moveGroupLeftAction: () => _moveBlock(block, left),
      if (right != null) _moveGroupRightAction: () => _moveBlock(block, right),
    };
  }

  @override
  Widget build(BuildContext context) {
    final LvGridThemeData theme = LvTheme.of(context).grid;
    final _ColumnView<R> view = _columnView;
    final List<LvGridColumn<R, Object?>> columns = view.columns;
    final _CellStyles cellStyles = _cellStyles = _CellStyles.resolve(
      context,
      style: theme.cellTextStyle,
      padding: theme.cellPadding,
      previous: _cellStyles,
    );
    final List<_CellStyle> cellText = <_CellStyle>[
      for (final LvGridColumn<R, Object?> c in columns)
        cellStyles.of(c.maxLines, c.alignment),
    ];
    final List<R>? rows = widget.rows;
    final LvGridCellValue? cellValue = widget.cellValue;
    final int rowCount = _rowCount;
    final LvGridController controller = _controller;
    assert(
      rows == null ||
          columns.every((LvGridColumn<R, Object?> c) => c.value != null),
      'Every column of an LvDataGrid over rows needs a value function.',
    );
    assert(
      !columns.any((LvGridColumn<R, Object?> c) => c._missingEditor),
      'An editable column of values other than String, num and bool needs '
      'an editorBuilder.',
    );
    // An order for another row count is out of date (a new one is on its
    // way).
    final Int32List? order = _shownOrder;
    final int shownCount = order?.length ?? rowCount;
    final _Groups? groups = order == null ? null : _groups;
    // Labels come from the column the groups were made for: the
    // controller may already name another one.
    final LvGridColumn<R, Object?>? groupColumn = groups == null
        ? null
        : columns
              .where((LvGridColumn<R, Object?> c) => c.id == groups.columnId)
              .firstOrNull;
    // Data rows that pass, collapsed or not, on every page; group header
    // rows don't count.
    int passingNow() {
      final Int32List? all = _allOrder;
      return (all == null ? null : _groups)?.rows.length ?? _allCount;
    }

    final (int pageCount, int page) = _pages;
    if (controller._shownRows.value != passingNow() ||
        controller._pageCount.value != pageCount ||
        controller._page != page) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted && identical(controller, _controller)) {
          controller._shownRows.value = passingNow();
          final (int pageCount, int page) = _pages;
          controller._pageCount.value = pageCount;
          // A page past the last shows the last: say so.
          controller.page = page;
        }
      });
    }
    final LvGridSort? sort = _controller.sort;
    final LvGridSelectionBehavior? selection = widget.selection;
    final bool content = widget.rowSizing == LvGridRowSizing.content;
    if (content) {
      // Text of another size or style lays out to other heights.
      final Object measuredFor = Object.hash(
        MediaQuery.maybeTextScalerOf(context),
        theme.cellTextStyle,
        theme.cellPadding,
      );
      if (_measuredFor != null && _measuredFor != measuredFor) {
        _heights.forgetAll();
      }
      _measuredFor = measuredFor;
    }

    // A drag on a header's end edge moves it on screen: to the left widens
    // a column in a right-to-left grid, where that edge is on the left.
    final bool rtl = _rtl;
    final Widget grid = _GridScrollView(
      vertical: _vertical,
      horizontal: _horizontal,
      rtl: rtl,
      delegate: TwoDimensionalChildBuilderDelegate(
        // No cell is kept alive out of view: an editor that scrolls away
        // commits, like one that loses focus.
        addAutomaticKeepAlives: false,
        // Text cells draw into the grid's layer; [_layered] gives the other
        // children a layer each, as this delegate would.
        addRepaintBoundaries: false,
        maxXIndex: columns.length - 1 + view.header.spans.length,
        maxYIndex: shownCount,
        builder: _layered((BuildContext context, ChildVicinity vicinity) {
          final int place = vicinity.xIndex;
          if (place >= columns.length) {
            // A group's header, in the header row.
            final int k = place - columns.length;
            if (vicinity.yIndex != 0 || k >= view.header.spans.length) {
              return const SizedBox.shrink();
            }
            final _HeaderSpan span = view.header.spans[k];
            final _Block block = _blockOfSpan(span);
            final int last = span.last;
            return _buildHeaderGroup(
              span.group,
              theme,
              gestures: _HeaderGestures(
                onResizeStart: () => _startResize(last),
                onResize: (double delta) => _resize(last, rtl ? -delta : delta),
                onResizeEnd: _endResize,
                onFit: () => _fit(last),
                onMoveStart: (Offset at) => _startMove(block, at),
                onMove: _move,
                onMoveEnd: _endMove,
                onMoveCancel: _cancelMove,
              ),
              moves: _movable(block),
              resizes: columns[last].resizable,
              dragging: _moving == block,
              actions: _groupActions(block),
            );
          }
          final LvGridColumn<R, Object?> column = columns[place];
          if (vicinity.yIndex == 0) {
            return column._buildHeader(
              theme,
              ascending: sort != null && sort.columnId == column.id
                  ? sort.ascending
                  : null,
              filtered: controller._filters.containsKey(column.id),
              onTap: column.sortable ? () => _toggleSort(column.id) : null,
              gestures: _HeaderGestures(
                onResizeStart: () => _startResize(place),
                onResize: (double delta) =>
                    _resize(place, rtl ? -delta : delta),
                onResizeEnd: _endResize,
                onFit: () => _fit(place),
                onMoveStart: (Offset at) => _startMove(_blockOf(place), at),
                onMove: _move,
                onMoveEnd: _endMove,
                onMoveCancel: _cancelMove,
              ),
              dragging: _moving == _blockOf(place),
              actions: _headerActions(place, column),
            );
          }
          final int position = vicinity.yIndex - 1;
          final int row = order == null ? position : order[position];
          if (row < 0) {
            // A group's header row, at column 0 only.
            if (groups == null || -row - 1 >= groups.length) {
              return const SizedBox.shrink();
            }
            final int group = -row - 1;
            final Object? key = groups.valueOf(group);
            final String? text = groupColumn?._textOf(key);
            final bool collapsed = controller.isGroupCollapsed(key);
            return _buildGroupHeader(
              theme,
              label: text == null || text.isEmpty ? '(blank)' : text,
              count: groups.countOf(group),
              collapsed: collapsed,
              rtl: rtl,
              onToggle: () => controller.setGroupCollapsed(key, !collapsed),
            );
          }
          final _Edit? edit = _edit;
          if (edit != null && edit.row == row && edit.columnId == column.id) {
            return _EditorFrame(
              edit: edit,
              theme: theme,
              onKey: _onEditorKey,
              onGone: _onEditorGone,
              child: column._buildEditor(
                context,
                edit,
                theme,
                onSubmitted: () => _commitEdit(),
                onToggle: () => setState(() => edit.value = edit.value != true),
              ),
            );
          }
          final Object? value = rows != null
              ? column._valueOf(rows[row])
              : cellValue!(row, view.source[place]);
          final Widget cell = column._buildCell(
            context,
            value,
            row,
            theme,
            cellText[place],
          );
          final bool editable = view.editable[place];
          if (selection == null && !editable) return cell;
          return Semantics(
            selected: selection == null ? null : controller.isSelected(row),
            customSemanticsActions: editable
                ? <CustomSemanticsAction, VoidCallback>{
                    _editAction: () => _startEditOf(row, column.id),
                  }
                : null,
            child: cell,
          );
        }),
      ),
      columnWidths: view.widths,
      rowCount: shownCount,
      dataRowCount: rowCount,
      rowHeight: widget.rowHeight,
      headerHeight: widget.headerHeight > 0 ? _headerExtent : 0,
      headerRowHeight: widget.headerHeight,
      headerLevels: view.header.levels(columns.length),
      headerSpans: view.header.spans,
      pinnedColumns: widget.pinnedColumns,
      frozenRows: widget.frozenRows,
      theme: theme,
      anchor: _anchor,
      rowSizing: widget.rowSizing,
      sizesRow: <bool>[
        for (final LvGridColumn<R, Object?> c in columns) c.sizesRow,
      ],
      heights: _heights,
      order: order,
      newOrders: _newOrders,
      selectedAt: selection == null
          ? null
          : (int p) {
              final int row = order == null ? p : order[p];
              return row >= 0 && controller.isSelected(row);
            },
      // While a cell is edited, its editor has the ring.
      focusPosition: _ringShown && _edit == null ? _focusPosition : null,
      focusColumn: _focusColumn,
      link: _link,
      dropX: _dropX,
    );

    // While an editor has focus, keys are its own.
    bool idle() => !(_edit?.focus.hasFocus ?? false);
    return Shortcuts(
      shortcuts: _gridShortcuts,
      child: Actions(
        actions: <Type, Action<Intent>>{
          _MoveIntent: _GridAction<_MoveIntent>(_onMove, enabled: idle),
          _PageIntent: _GridAction<_PageIntent>(_onPage, enabled: idle),
          _EdgeIntent: _GridAction<_EdgeIntent>(_onEdge, enabled: idle),
          _SelectIntent: _GridAction<_SelectIntent>(
            _onSelect,
            enabled: () =>
                idle() &&
                (_focusPosition == -1 ||
                    _focusGroup != null ||
                    (selection != null && _focusPosition != null)),
          ),
          _ActivateIntent: _GridAction<_ActivateIntent>(
            (_ActivateIntent _) => _focusGroup != null
                ? _toggleFocusedGroup()
                : _focusPosition == -1
                ? _sortByFocused()
                : _editFocused(),
            enabled: () =>
                idle() &&
                (_focusPosition == -1 || _focusGroup != null || _focusEditable),
          ),
          _EditIntent: _GridAction<_EditIntent>(
            (_EditIntent _) => _editFocused(),
            enabled: () => idle() && _focusEditable,
          ),
          _MoveColumnIntent: _GridAction<_MoveColumnIntent>(
            (_MoveColumnIntent intent) => _moveFocused(intent.by),
            enabled: () => idle() && _focusPosition != null,
          ),
          _ResizeColumnIntent: _GridAction<_ResizeColumnIntent>(
            (_ResizeColumnIntent intent) => _resizeFocused(intent.by),
            enabled: () => idle() && _focusPosition != null,
          ),
          _SelectAllIntent: _GridAction<_SelectAllIntent>(
            (_SelectAllIntent _) => _shownOrder == null
                ? controller.selectRange(0, _rowCount)
                : controller.selectRows(<int>[
                    for (final int row in _shownOrder!)
                      if (row >= 0) row,
                  ]),
            enabled: () =>
                idle() && selection?.mode == LvGridSelectionMode.multiple,
          ),
          _ClearSelectionIntent: _GridAction<_ClearSelectionIntent>(
            (_ClearSelectionIntent _) =>
                _edit != null ? _cancelEdit() : controller.clearSelection(),
            // It also cancels an edit waiting out of view.
            enabled: () =>
                idle() &&
                (_edit != null ||
                    (selection != null && controller.selectedCount > 0)),
          ),
        },
        child: Focus(
          focusNode: _focusNode,
          onFocusChange: (bool _) => _updateRing(),
          onKeyEvent: _onGridKey,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: _onTapUp,
            child: grid,
          ),
        ),
      ),
    );
  }
}

/// The columns of a grid in the order shown, and how wide they are.
final class _ColumnView<R> {
  _ColumnView(this.columns, this.source, this.widths, this.header);

  final List<LvGridColumn<R, Object?>> columns;

  /// The place in [LvDataGrid.columns] of each column shown.
  final List<int> source;

  final List<double> widths;

  /// Where the group headers go over the columns.
  final _HeaderLayout header;

  /// Whether each column's cells are editable.
  late final List<bool> editable = <bool>[
    for (final LvGridColumn<R, Object?> c in columns) c._editorKind != null,
  ];

  /// The widths of the columns whose cells size rows and may be as tall
  /// as they are narrow, by id. A default cell of one line is as tall at
  /// any width.
  Map<String, double> get sizingWidths => <String, double>{
    for (int i = 0; i < columns.length; i++)
      if (columns[i].sizesRow &&
          (columns[i].maxLines != 1 || columns[i].cellBuilder != null))
        columns[i].id: widths[i],
  };
}

/// Columns that move together, as places [first] to [last] of the view: a
/// column, or a group's run. Its siblings are the columns and groups at
/// header row [level] within the group above it.
typedef _Block = ({int first, int last, int level});

/// How much a key or a screen reader's action widens or narrows a column.
const double _resizeStep = 16;

const CustomSemanticsAction _moveLeftAction = CustomSemanticsAction(
  label: 'Move column left',
);
const CustomSemanticsAction _moveRightAction = CustomSemanticsAction(
  label: 'Move column right',
);
const CustomSemanticsAction _moveGroupLeftAction = CustomSemanticsAction(
  label: 'Move group left',
);
const CustomSemanticsAction _moveGroupRightAction = CustomSemanticsAction(
  label: 'Move group right',
);
const CustomSemanticsAction _widenAction = CustomSemanticsAction(
  label: 'Widen column',
);
const CustomSemanticsAction _narrowAction = CustomSemanticsAction(
  label: 'Narrow column',
);
const CustomSemanticsAction _fitAction = CustomSemanticsAction(
  label: 'Fit column to its content',
);

/// Where the grid's state finds its render object, to measure cells for a
/// fit.
class _GridLink {
  _RenderGrid? grid;
}

/// Rows inserted or removed since the last layout while unsorted. Layout
/// takes them, and keeps the first row on screen where it was.
class _GridAnchor {
  final List<_RowChange> pending = <_RowChange>[];

  List<_RowChange> take() {
    if (pending.isEmpty) return const <_RowChange>[];
    final List<_RowChange> changes = List<_RowChange>.of(pending);
    pending.clear();
    return changes;
  }
}

/// The grid's scroll view. In a right-to-left grid ([rtl]) the horizontal
/// axis points left: its position counts from the right edge, where the
/// first columns are, as a horizontal list's does.
class _GridScrollView extends TwoDimensionalScrollView {
  _GridScrollView({
    required ScrollController vertical,
    required ScrollController horizontal,
    required bool rtl,
    required super.delegate,
    required this.columnWidths,
    required this.rowCount,
    required this.rowHeight,
    required this.headerHeight,
    required this.headerRowHeight,
    required this.headerLevels,
    required this.headerSpans,
    required this.pinnedColumns,
    required this.frozenRows,
    required this.theme,
    required this.anchor,
    required this.rowSizing,
    required this.sizesRow,
    required this.heights,
    required this.order,
    required this.newOrders,
    required this.dataRowCount,
    required this.selectedAt,
    required this.focusPosition,
    required this.focusColumn,
    required this.link,
    required this.dropX,
  }) : super(
         verticalDetails: ScrollableDetails.vertical(controller: vertical),
         horizontalDetails: ScrollableDetails.horizontal(
           controller: horizontal,
           reverse: rtl,
         ),
       );

  final List<double> columnWidths;
  final int rowCount;
  final double rowHeight;
  final double headerHeight;
  final double headerRowHeight;
  final List<int> headerLevels;
  final List<_HeaderSpan> headerSpans;
  final int pinnedColumns;
  final int frozenRows;
  final LvGridThemeData theme;
  final _GridAnchor anchor;
  final LvGridRowSizing rowSizing;
  final List<bool> sizesRow;
  final _RowHeights heights;
  final Int32List? order;

  /// How many sorts, filters and groupings have arrived: the render object
  /// lays out a new one without its cache area at first.
  final int newOrders;
  final int dataRowCount;
  final bool Function(int position)? selectedAt;
  final int? focusPosition;
  final int focusColumn;
  final _GridLink link;
  final double? dropX;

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
      horizontalAxisDirection: horizontalDetails.direction,
      delegate: delegate,
      mainAxis: mainAxis,
      clipBehavior: clipBehavior,
      columnWidths: columnWidths,
      rowCount: rowCount,
      rowHeight: rowHeight,
      headerHeight: headerHeight,
      headerRowHeight: headerRowHeight,
      headerLevels: headerLevels,
      headerSpans: headerSpans,
      pinnedColumns: pinnedColumns,
      frozenRows: frozenRows,
      theme: theme,
      anchor: anchor,
      rowSizing: rowSizing,
      sizesRow: sizesRow,
      heights: heights,
      order: order,
      newOrders: newOrders,
      dataRowCount: dataRowCount,
      selectedAt: selectedAt,
      focusPosition: focusPosition,
      focusColumn: focusColumn,
      link: link,
      dropX: dropX,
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
    required this.headerRowHeight,
    required this.headerLevels,
    required this.headerSpans,
    required this.pinnedColumns,
    required this.frozenRows,
    required this.theme,
    required this.anchor,
    required this.rowSizing,
    required this.sizesRow,
    required this.heights,
    required this.order,
    required this.newOrders,
    required this.dataRowCount,
    required this.selectedAt,
    required this.focusPosition,
    required this.focusColumn,
    required this.link,
    required this.dropX,
  });

  final List<double> columnWidths;
  final int rowCount;
  final double rowHeight;
  final double headerHeight;
  final double headerRowHeight;
  final List<int> headerLevels;
  final List<_HeaderSpan> headerSpans;
  final int pinnedColumns;
  final int frozenRows;
  final LvGridThemeData theme;
  final _GridAnchor anchor;
  final LvGridRowSizing rowSizing;
  final List<bool> sizesRow;
  final _RowHeights heights;
  final Int32List? order;

  /// How many sorts, filters and groupings have arrived: the render object
  /// lays out a new one without its cache area at first.
  final int newOrders;
  final int dataRowCount;
  final bool Function(int position)? selectedAt;
  final int? focusPosition;
  final int focusColumn;
  final _GridLink link;
  final double? dropX;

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
      headerRowHeight: headerRowHeight,
      headerLevels: headerLevels,
      headerSpans: headerSpans,
      pinnedColumns: pinnedColumns,
      frozenRows: frozenRows,
      theme: theme,
      anchor: anchor,
      rowSizing: rowSizing,
      sizesRow: sizesRow,
      heights: heights,
      order: order,
      newOrders: newOrders,
      dataRowCount: dataRowCount,
      selectedAt: selectedAt,
      focusPosition: focusPosition,
      focusColumn: focusColumn,
      link: link,
      dropX: dropX,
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
      ..headerRowHeight = headerRowHeight
      ..headerLevels = headerLevels
      ..headerSpans = headerSpans
      ..pinnedColumns = pinnedColumns
      ..frozenRows = frozenRows
      ..theme = theme
      ..anchor = anchor
      ..rowSizing = rowSizing
      ..sizesRow = sizesRow
      ..heights = heights
      ..order = order
      ..newOrders = newOrders
      ..dataRowCount = dataRowCount
      ..selectedAt = selectedAt
      ..focusPosition = focusPosition
      ..focusColumn = focusColumn
      ..link = link
      ..dropX = dropX;
  }
}
