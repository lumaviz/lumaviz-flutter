part of 'data_grid.dart';

/// The grid's viewport, on the framework's `RenderTwoDimensionalViewport`
/// (ADR-0003).
///
/// A layout pass touches only the rows and columns inside the viewport and
/// its cache area. With fixed row heights, row geometry is arithmetic; with
/// content-sized rows it comes from [_RowHeights], whose queries are
/// O(log n). Either way a 1M-row grid costs about the same per frame as a
/// 100-row one. Column edges are prefix sums, searched by bisection.
///
/// Children are addressed by [ChildVicinity]: `xIndex` is the column,
/// `yIndex` is 0 for the header row and `row + 1` for data rows. Group
/// headers are in the header row too, after the columns: span `k` of
/// [headerSpans] is at `xIndex` column count + `k`.
///
/// In a right-to-left grid the horizontal axis points left, so columns run
/// from the right edge, the pinned ones there, and the framework mirrors
/// where each child paints. Layout works from the start edge either way;
/// what the grid paints itself goes through [_onScreen], and hit tests
/// mirror the pointer.
///
/// From the top, the viewport has three bands: the header row, the frozen
/// rows, and the rows that scroll. A row at display position `p` that
/// scrolls sits at `header + top(p) - pixels`, whether rows are frozen or
/// not; the frozen rows sit at `header + top(p)` and cover the rows that
/// scroll under them. So freezing rows changes neither the scroll extent
/// nor where a row that scrolls is drawn.
class _RenderGrid extends RenderTwoDimensionalViewport {
  _RenderGrid({
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.delegate,
    required super.mainAxis,
    required super.childManager,
    super.clipBehavior,
    required this._columnWidths,
    required this._rowCount,
    required this._rowHeight,
    required this._headerHeight,
    required this._headerRowHeight,
    required this._headerLevels,
    required this._headerSpans,
    required this._pinnedColumns,
    required this._frozenRows,
    required this._theme,
    required this._anchor,
    required this._rowSizing,
    required this._sizesRow,
    required this._heights,
    required this._order,
    required this._newOrders,
    required this._dataRowCount,
    required this._selectedAt,
    required this._focusPosition,
    required this._focusColumn,
    required this._link,
    required this._dropX,
  }) {
    _computeOffsets();
  }

  /// The framework's default cache area, 250 px. Its name moves from
  /// `RenderAbstractViewport.defaultCacheExtent` to
  /// `kDefaultScrollCacheExtent` after Flutter 3.50, so the value is written
  /// out until the oldest Flutter supported has the new name.
  static const double _cacheExtent = 250;

  /// The cache area this layout uses: none for the first layout of a new
  /// order, see [newOrders].
  double get _cache => _fresh ? 0 : _cacheExtent;

  List<double> get columnWidths => _columnWidths;
  List<double> _columnWidths;
  set columnWidths(List<double> value) {
    if (listEquals(value, _columnWidths)) return;
    _columnWidths = value;
    _computeOffsets();
    markNeedsLayout();
  }

  int get rowCount => _rowCount;
  int _rowCount;
  set rowCount(int value) {
    if (value == _rowCount) return;
    _rowCount = value;
    markNeedsLayout();
  }

  double get rowHeight => _rowHeight;
  double _rowHeight;
  set rowHeight(double value) {
    if (value == _rowHeight) return;
    _rowHeight = value;
    markNeedsLayout();
  }

  /// The height of the whole header: every header row.
  double get headerHeight => _headerHeight;
  double _headerHeight;
  set headerHeight(double value) {
    if (value == _headerHeight) return;
    _headerHeight = value;
    markNeedsLayout();
  }

  /// The height of one header row.
  double get headerRowHeight => _headerRowHeight;
  double _headerRowHeight;
  set headerRowHeight(double value) {
    if (value == _headerRowHeight) return;
    _headerRowHeight = value;
    _lineTops = null;
    markNeedsLayout();
  }

  /// Per column: how many group rows sit above its header.
  List<int> get headerLevels => _headerLevels;
  List<int> _headerLevels;
  set headerLevels(List<int> value) {
    if (listEquals(value, _headerLevels)) return;
    _headerLevels = value;
    _lineTops = null;
    markNeedsLayout();
  }

  /// The group headers, over runs of columns.
  List<_HeaderSpan> get headerSpans => _headerSpans;
  List<_HeaderSpan> _headerSpans;
  set headerSpans(List<_HeaderSpan> value) {
    if (listEquals(value, _headerSpans)) return;
    _headerSpans = value;
    _lineTops = null;
    markNeedsLayout();
  }

  int get pinnedColumns => _pinnedColumns;
  int _pinnedColumns;
  set pinnedColumns(int value) {
    if (value == _pinnedColumns) return;
    _pinnedColumns = value;
    markNeedsLayout();
  }

  /// How many of the rows shown, from the top, stay under the header while
  /// the others scroll. Fewer freeze when they would take more than half
  /// the height below the header: [frozenCount] says how many did.
  int get frozenRows => _frozenRows;
  int _frozenRows;
  set frozenRows(int value) {
    if (value == _frozenRows) return;
    _frozenRows = value;
    markNeedsLayout();
  }

  /// How many rows the last layout froze.
  int get frozenCount => _frozen;
  int _frozen = 0;

  /// The height of the rows the last layout froze.
  double get frozenExtent => _frozenExtent;
  double _frozenExtent = 0;

  /// With content-sized rows: the tops of the frozen rows, and the bottom
  /// of the last.
  List<double> _frozenTops = const <double>[0];

  LvGridThemeData get theme => _theme;
  LvGridThemeData _theme;
  set theme(LvGridThemeData value) {
    if (value == _theme) return;
    _theme = value;
    markNeedsPaint();
  }

  _GridAnchor get anchor => _anchor;
  _GridAnchor _anchor;
  set anchor(_GridAnchor value) {
    _anchor = value;
    if (value.pending.isNotEmpty) markNeedsLayout();
  }

  LvGridRowSizing get rowSizing => _rowSizing;
  LvGridRowSizing _rowSizing;
  set rowSizing(LvGridRowSizing value) {
    if (value == _rowSizing) return;
    _rowSizing = value;
    markNeedsLayout();
  }

  /// Per column: whether its cells count toward a content-sized row.
  List<bool> get sizesRow => _sizesRow;
  List<bool> _sizesRow;
  set sizesRow(List<bool> value) {
    if (listEquals(value, _sizesRow)) return;
    _sizesRow = value;
    if (_content) markNeedsLayout();
  }

  _RowHeights get heights => _heights;
  _RowHeights _heights;
  set heights(_RowHeights value) {
    if (identical(value, _heights) && value.version == _heightsVersion) return;
    _heights = value;
    if (_content) markNeedsLayout();
  }

  /// The [_RowHeights.version] the last layout saw.
  int _heightsVersion = -1;

  /// The data row shown at each position, or `null` for the data's order.
  /// Content-sized rows keep their heights by data row.
  Int32List? get order => _order;
  Int32List? _order;
  set order(Int32List? value) {
    if (identical(value, _order)) return;
    _order = value;
    // Group header rows lay out apart from the cells, in either sizing.
    markNeedsLayout();
  }

  /// How many sorts, filters and groupings have arrived. A new one changes
  /// most cells in view at once, so its first layout leaves out the cache
  /// area, whose cells then come a frame later: the new rows show that much
  /// sooner, about twice as soon on a phone, where the cache area holds as
  /// many cells as the view.
  int get newOrders => _newOrders;
  int _newOrders;
  set newOrders(int value) {
    if (value == _newOrders) return;
    _newOrders = value;
    _fresh = true;
    markNeedsLayout();
  }

  /// Whether the next layout is the first of a new order.
  bool _fresh = false;

  /// How many rows the data has; [rowCount] is how many are shown.
  int get dataRowCount => _dataRowCount;
  int _dataRowCount;
  set dataRowCount(int value) {
    if (value == _dataRowCount) return;
    _dataRowCount = value;
    markNeedsLayout();
  }

  /// Whether the row at a display position is selected; `null` when the
  /// grid has no selection.
  bool Function(int position)? get selectedAt => _selectedAt;
  bool Function(int position)? _selectedAt;
  set selectedAt(bool Function(int position)? value) {
    if (identical(value, _selectedAt)) return;
    _selectedAt = value;
    markNeedsPaint();
  }

  /// The display position of the cell with the focus ring, -1 for the
  /// header, or `null` for no ring.
  int? get focusPosition => _focusPosition;
  int? _focusPosition;
  set focusPosition(int? value) {
    if (value == _focusPosition) return;
    _focusPosition = value;
    markNeedsPaint();
  }

  int get focusColumn => _focusColumn;
  int _focusColumn;
  set focusColumn(int value) {
    if (value == _focusColumn) return;
    _focusColumn = value;
    markNeedsPaint();
  }

  /// Where the grid's state finds this render object, to measure cells.
  _GridLink get link => _link;
  _GridLink _link;
  set link(_GridLink value) {
    if (identical(value, _link)) return;
    if (identical(_link.grid, this)) _link.grid = null;
    _link = value;
    if (attached) _link.grid = this;
  }

  /// Where a dragged column would go: a line at this distance from the
  /// viewport's start edge, or `null` while no column is dragged.
  double? get dropX => _dropX;
  double? _dropX;
  set dropX(double? value) {
    if (value == _dropX) return;
    _dropX = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _link.grid = this;
  }

  @override
  void detach() {
    if (identical(_link.grid, this)) _link.grid = null;
    super.detach();
  }

  /// The widest that [column]'s header and its cells on screen want to be,
  /// by their intrinsic widths. Group header rows don't count.
  double fitWidth(int column) {
    double widest = 0;
    final RenderBox? header = getChildFor(
      ChildVicinity(xIndex: column, yIndex: 0),
    );
    if (header != null) {
      widest = header.getMaxIntrinsicWidth(double.infinity);
    }
    void visit(int position) {
      if (_isGroupRow(position)) return;
      final RenderBox? cell = getChildFor(
        ChildVicinity(xIndex: column, yIndex: position + 1),
      );
      if (cell == null) return;
      widest = math.max(widest, cell.getMaxIntrinsicWidth(double.infinity));
    }

    for (int position = 0; position < _frozen; position++) {
      visit(position);
    }
    final double top = verticalOffset.pixels;
    final double bottom =
        top + math.max(0.0, viewportDimension.height - _headerHeight);
    for (
      int position = math.max(_frozen, _rowAt(top + _frozenExtent));
      position < _rowCount && _rowTop(position) < bottom;
      position++
    ) {
      visit(position);
    }
    return widest;
  }

  bool get _content => _rowSizing == LvGridRowSizing.content;

  /// Whether columns run from the right edge.
  bool get _rtl => horizontalAxisDirection == AxisDirection.left;

  /// [rect], measured from the viewport's start edge, where it shows on
  /// screen: mirrored in a right-to-left grid.
  Rect _onScreen(Rect rect) {
    if (!_rtl) return rect;
    final double width = viewportDimension.width;
    return Rect.fromLTRB(
      width - rect.right,
      rect.top,
      width - rect.left,
      rect.bottom,
    );
  }

  /// The height of every data row together.
  double get _rowsExtent => _content ? _heights.total : _rowCount * _rowHeight;

  /// The top of the row at display [position], from the top of row 0.
  double _rowTop(int position) =>
      _content ? _heights.offsetOf(position) : position * _rowHeight;

  /// The row that holds [offset], from the top of row 0, clamped to the
  /// rows.
  int _rowAt(double offset) {
    if (_rowCount == 0 || offset <= 0) return 0;
    if (_content) return _heights.positionAt(offset);
    return math.min(_rowCount - 1, (offset / _rowHeight).floor());
  }

  /// Column start edges from the start of the content; `_offsets[n]` is the
  /// total width.
  List<double> _offsets = const <double>[0];

  void _computeOffsets() {
    _lineTops = null;
    final List<double> offsets = List<double>.filled(
      _columnWidths.length + 1,
      0,
    );
    for (int c = 0; c < _columnWidths.length; c++) {
      offsets[c + 1] = offsets[c] + _columnWidths[c];
    }
    _offsets = offsets;
  }

  int get _columnCount => _columnWidths.length;
  int get _pinned => math.min(_pinnedColumns, _columnCount);

  /// The top of the header of [column], below its groups' rows.
  double _headerTopOf(int column) => column < _headerLevels.length
      ? _headerLevels[column] * _headerRowHeight
      : 0;

  /// Whether a child sits among the pinned columns.
  bool _pinnedChild(ChildVicinity vicinity) {
    final int x = vicinity.xIndex;
    if (vicinity.yIndex == 0 && x >= _columnCount) {
      final int span = x - _columnCount;
      return span < _headerSpans.length && _headerSpans[span].first < _pinned;
    }
    return x < _pinned;
  }

  /// Per column: where the grid line at its end edge starts in the header,
  /// at the top of the highest header that ends there.
  List<double>? _lineTops;
  List<double> get _headerLineTops {
    final List<double>? known = _lineTops;
    if (known != null && known.length == _columnCount) return known;
    final List<double> tops = <double>[
      for (int c = 0; c < _columnCount; c++) _headerTopOf(c),
    ];
    for (final _HeaderSpan span in _headerSpans) {
      if (span.last >= _columnCount) continue;
      tops[span.last] = math.min(
        tops[span.last],
        span.level * _headerRowHeight,
      );
    }
    return _lineTops = tops;
  }

  // What the last layout pass placed, for painting.
  late int _laidOutRowCount = _rowCount;
  int _firstRow = 0;
  int _rowEnd = 0;
  int _firstColumn = 0;
  int _lastColumn = -1;

  /// With content-sized rows: the tops of rows [_firstRow] to [_rowEnd]
  /// from the top of row 0, and the bottom of the last.
  List<double> _tops = const <double>[0];

  // The first row on screen below the frozen ones at the end of the last
  // layout, how far into it their edge was, and the position: rows inserted
  // or removed above it keep it in place.
  int _anchorRow = 0;
  double _anchorInto = 0;
  double _anchorPixels = 0;

  /// Whether the row at display [position] is a group's header row: a
  /// negative entry in [order]. It has one child, at column 0, as wide as
  /// the grid, which stays put as the grid scrolls sideways.
  bool _isGroupRow(int position) {
    final Int32List? order = _order;
    return order != null &&
        position >= 0 &&
        position < order.length &&
        order[position] < 0;
  }

  /// The width of a group's header row: the columns' width, at most the
  /// viewport's.
  double get _groupWidth =>
      math.min(viewportDimension.width, _offsets[_columnCount]);

  /// Content space top of the row at display [row], as last laid out.
  double _laidOutTop(int row) {
    if (!_content) return row * _rowHeight;
    return row < _frozen ? _frozenTops[row] : _tops[row - _firstRow];
  }

  /// Height of the row at display [row], as last laid out.
  double _laidOutHeight(int row) {
    if (!_content) return _rowHeight;
    if (row < _frozen) return _frozenTops[row + 1] - _frozenTops[row];
    return _tops[row - _firstRow + 1] - _tops[row - _firstRow];
  }

  /// The band the row at display [position] is drawn in; -1 is the header.
  _Band _bandAt(int position) => position < 0
      ? _Band.header
      : position < _frozen
      ? _Band.frozen
      : _Band.body;

  /// The band a child is drawn in.
  _Band _bandOf(ChildVicinity vicinity) => _bandAt(vicinity.yIndex - 1);

  /// The first column at or after [from] whose end edge is past [x].
  int _firstColumnEndingAfter(double x, int from) {
    int lo = from;
    int hi = _columnCount - 1;
    while (lo < hi) {
      final int mid = (lo + hi) >> 1;
      if (_offsets[mid + 1] > x) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo;
  }

  /// The last column at or after [from] whose start edge is before [x].
  int _lastColumnStartingBefore(double x, int from) {
    int lo = from;
    int hi = _columnCount - 1;
    while (lo < hi) {
      final int mid = (lo + hi + 1) >> 1;
      if (_offsets[mid] < x) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  @override
  void layoutChildSequence() {
    final Size viewport = viewportDimension;
    final bool content = _content;
    if (content) {
      _heights.sync(_dataRowCount, _order, _rowHeight);
      _heightsVersion = _heights.version;
    }

    // Rows inserted or removed above the first row on screen move it; the
    // controller asked to keep it in place. At the very top, new rows come
    // into view. When the data shrinks, a position past the new end jumps
    // to it, rather than springing back as after an overscroll.
    final List<_RowChange> changes = _anchor.take();
    final double pixels = verticalOffset.pixels;
    double target = pixels;
    if (changes.isNotEmpty && pixels > 0 && _rowCount > 0) {
      int first = _anchorRow;
      for (final _RowChange change in changes) {
        switch (change.kind) {
          case _ChangeKind.insert:
            if (change.index <= first) first += change.count;
          case _ChangeKind.remove:
            first -= (first - change.index).clamp(0, change.count);
          case _ChangeKind.change:
          case _ChangeKind.reset:
            break;
        }
      }
      first = first.clamp(0, _rowCount - 1);
      // From the frozen rows' edge: a frozen row that changes height moves
      // the edge and the rows below alike.
      target =
          _rowTop(first) -
          _rowTop(math.min(_frozen, _rowCount)) +
          _anchorInto +
          (pixels - _anchorPixels);
    }
    double maxVertical = math.max(
      0.0,
      _rowsExtent + _headerHeight - viewport.height,
    );
    if (target != pixels || _rowCount < _laidOutRowCount) {
      target = target.clamp(0.0, maxVertical);
    }
    if (target != pixels) verticalOffset.correctBy(target - pixels);
    _laidOutRowCount = _rowCount;

    // Content dimensions before the rows are chosen, so the position has
    // taken any correction.
    final double maxHorizontal = math.max(
      0.0,
      _offsets[_columnCount] - viewport.width,
    );
    _applyDimensions(maxVertical, maxHorizontal);

    final int pinned = _pinned;
    final double pinnedWidth = _offsets[pinned];
    final double hPixels = horizontalOffset.pixels;
    final double bodyHeight = math.max(0.0, viewport.height - _headerHeight);

    // Scrolling columns that reach into the viewport or the cache area.
    int firstColumn = pinned;
    int lastColumn = pinned - 1;
    if (pinned < _columnCount) {
      firstColumn = _firstColumnEndingAfter(
        hPixels + pinnedWidth - _cache,
        pinned,
      );
      lastColumn = _lastColumnStartingBefore(
        hPixels + viewport.width + _cache,
        pinned,
      );
    }
    _firstColumn = firstColumn;
    _lastColumn = lastColumn;

    if (content) {
      // Scrolled to the end, the grid stays there as the last rows grow.
      final double pixelsNow = verticalOffset.pixels;
      _layoutContentRows(
        hPixels,
        bodyHeight,
        stickToEnd: pixelsNow > 0 && pixelsNow >= maxVertical - 0.5,
      );
      // Measuring may have made the rows taller.
      maxVertical = math.max(
        0.0,
        _rowsExtent + _headerHeight - viewport.height,
      );
      _applyDimensions(maxVertical, maxHorizontal);
    } else {
      _layoutFixedRows(hPixels, bodyHeight);
    }

    if (_headerHeight > 0) {
      for (int c = firstColumn; c <= lastColumn; c++) {
        final double top = _headerTopOf(c);
        _place(c, 0, _offsets[c] - hPixels, top, _headerHeight - top);
      }
      for (int c = 0; c < pinned; c++) {
        final double top = _headerTopOf(c);
        _place(c, 0, _offsets[c], top, _headerHeight - top);
      }
      for (int k = 0; k < _headerSpans.length; k++) {
        final _HeaderSpan span = _headerSpans[k];
        if (span.last >= _columnCount) continue;
        final bool pinnedSpan = span.first < pinned;
        // A scrolling group's header is laid out while any of its columns
        // is.
        if (!pinnedSpan &&
            (span.last < firstColumn || span.first > lastColumn)) {
          continue;
        }
        final RenderBox? child = buildOrObtainChildFor(
          ChildVicinity(xIndex: _columnCount + k, yIndex: 0),
        );
        if (child == null) continue;
        child.layout(
          BoxConstraints.tightFor(
            width: _offsets[span.last + 1] - _offsets[span.first],
            height: _headerRowHeight,
          ),
        );
        parentDataOf(child).layoutOffset = Offset(
          _offsets[span.first] - (pinnedSpan ? 0 : hPixels),
          span.level * _headerRowHeight,
        );
      }
    }

    // The first row that shows below the frozen ones, and how far it is
    // under their edge.
    final double v = verticalOffset.pixels;
    _anchorRow = _rowAt(v + _frozenExtent);
    _anchorInto = v + _frozenExtent - _rowTop(_anchorRow);
    _anchorPixels = v;

    if (_fresh) {
      // The cache area's cells, in the next frame.
      _fresh = false;
      SchedulerBinding.instance.addPostFrameCallback((Duration _) {
        if (attached) markNeedsLayout();
      }, debugLabel: 'LvDataGrid.cacheArea');
    }
  }

  void _applyDimensions(double maxVertical, double maxHorizontal) {
    for (int pass = 0; pass < 3; pass++) {
      final bool vertical = verticalOffset.applyContentDimensions(
        0,
        maxVertical,
      );
      final bool horizontal = horizontalOffset.applyContentDimensions(
        0,
        maxHorizontal,
      );
      if (vertical && horizontal) break;
    }
  }

  /// The frozen rows, then the rows that reach into the viewport or the
  /// cache area below them, all [_rowHeight] tall.
  void _layoutFixedRows(double hPixels, double bodyHeight) {
    final double vPixels = verticalOffset.pixels;
    int frozen = 0;
    int firstRow = 0;
    int rowEnd = 0;
    if (_rowCount > 0 && _columnCount > 0) {
      frozen = math.min(
        math.min(_frozenRows, _rowCount),
        (bodyHeight / 2 / _rowHeight).floor(),
      );
      final double band = frozen * _rowHeight;
      rowEnd = math.min(
        _rowCount,
        ((vPixels + bodyHeight + _cache) / _rowHeight).ceil(),
      );
      firstRow = math.min(
        rowEnd,
        math.max(frozen, ((vPixels + band - _cache) / _rowHeight).floor()),
      );
    }
    _frozen = frozen;
    _frozenExtent = frozen * _rowHeight;
    _firstRow = firstRow;
    _rowEnd = rowEnd;

    for (int row = 0; row < frozen; row++) {
      _placeFixedRow(row, _headerHeight + row * _rowHeight, hPixels);
    }
    for (int row = firstRow; row < rowEnd; row++) {
      _placeFixedRow(row, _headerHeight + row * _rowHeight - vPixels, hPixels);
    }
  }

  void _placeFixedRow(int row, double y, double hPixels) {
    if (_isGroupRow(row)) {
      _placeGroup(row, y);
      return;
    }
    for (int c = _firstColumn; c <= _lastColumn; c++) {
      _place(c, row + 1, _offsets[c] - hPixels, y, _rowHeight);
    }
    for (int c = 0; c < _pinned; c++) {
      _place(c, row + 1, _offsets[c], y, _rowHeight);
    }
  }

  // Scratch lists for a content-sized layout pass.
  final List<RenderBox> _measured = <RenderBox>[];
  final List<(RenderBox, int, int)> _placed = <(RenderBox, int, int)>[];

  /// The frozen rows, then the rows that reach into the viewport or the
  /// cache area below them, each as tall as its tallest cell in the columns
  /// that size rows.
  ///
  /// The frozen rows are measured first, as many as fit in half the
  /// height. One that changes height moves the rows below with the band's
  /// edge, so what shows under the band stays put. Rows that scroll under
  /// the band and change height move the position by as much, for the same
  /// reason. Scrolled to the end, rows are laid out from the last one up,
  /// and the grid stays at the end as they grow.
  void _layoutContentRows(
    double hPixels,
    double bodyHeight, {
    required bool stickToEnd,
  }) {
    final _RowHeights heights = _heights;
    final int pinned = _pinned;
    _placed.clear();
    if (_rowCount == 0 || _columnCount == 0) {
      _frozen = 0;
      _frozenExtent = 0;
      _frozenTops = const <double>[0];
      _firstRow = 0;
      _rowEnd = 0;
      _tops = const <double>[0];
      return;
    }
    final List<bool> sizes = _sizesRow;
    // The columns in view, then the measuring columns out of view.
    final List<int> columns = <int>[
      for (int c = 0; c < pinned; c++) c,
      for (int c = _firstColumn; c <= _lastColumn; c++) c,
    ];
    final List<int> outOfView = <int>[
      for (int c = pinned; c < _columnCount; c++)
        if (c < sizes.length &&
            sizes[c] &&
            (c < _firstColumn || c > _lastColumn))
          c,
    ];

    // A row that doesn't fit goes with the rows that scroll. A child is laid
    // out once a pass, so they take the height it was measured at, and keep
    // what shows in place if that changed its height.
    final int candidates = math.min(_frozenRows, _rowCount);
    final List<double> frozenTops = candidates == 0
        ? const <double>[0]
        : <double>[0];
    int overflow = -1;
    double overflowHeight = 0;
    for (int p = 0; p < candidates; p++) {
      final double height = _layoutRow(p, columns, outOfView);
      if (frozenTops.last + height > bodyHeight / 2) {
        overflow = p;
        overflowHeight = height;
        break;
      }
      heights.setHeight(p, height);
      frozenTops.add(frozenTops.last + height);
    }
    double layOut(int position) => position == overflow
        ? overflowHeight
        : _layoutRow(position, columns, outOfView);
    final int frozen = frozenTops.length - 1;
    final double band = frozenTops.last;
    _frozen = frozen;
    _frozenExtent = band;
    _frozenTops = frozenTops;

    if (stickToEnd) {
      int position = _rowCount - 1;
      double filled = 0;
      while (position >= frozen && filled < bodyHeight - band + _cache) {
        final double height = layOut(position);
        heights.setHeight(position, height);
        filled += height;
        position--;
      }
      if (overflow > position) heights.setHeight(overflow, overflowHeight);
      _firstRow = position + 1;
      _rowEnd = _rowCount;
      final double end = math.max(0.0, heights.total - bodyHeight);
      verticalOffset.correctBy(end - verticalOffset.pixels);
    } else {
      final double vPixels = verticalOffset.pixels;
      int position = math.max(
        frozen,
        heights.positionAt(math.max(0.0, vPixels + band - _cache)),
      );
      final int anchor = heights.positionAt(math.max(0.0, vPixels + band));
      double correction = 0;
      // Above the cache area, it scrolled under the frozen rows.
      if (overflow >= 0 && overflow < position) {
        correction += heights.setHeight(overflow, overflowHeight);
      }
      double top = heights.offsetOf(position);
      _firstRow = position;
      while (position < _rowCount &&
          top < vPixels + correction + bodyHeight + _cache) {
        final double height = layOut(position);
        final double delta = heights.setHeight(position, height);
        if (position < anchor) correction += delta;
        top += height;
        position++;
      }
      _rowEnd = position;
      if (correction != 0) verticalOffset.correctBy(correction);
    }

    // Row tops, now that the heights are known.
    final List<double> tops = <double>[heights.offsetOf(_firstRow)];
    for (int p = _firstRow; p < _rowEnd; p++) {
      tops.add(tops.last + heights.heightAt(p));
    }
    _tops = tops;
    final double vPixels = verticalOffset.pixels;
    for (final (RenderBox child, int c, int p) in _placed) {
      final double top = p < frozen
          ? frozenTops[p]
          : (p >= _firstRow && p < _rowEnd
                    ? tops[p - _firstRow]
                    : heights.offsetOf(p)) -
                vPixels;
      parentDataOf(child).layoutOffset = Offset(
        c < 0
            ? 0 // a group's header row
            : c < pinned
            ? _offsets[c]
            : _offsets[c] - hPixels,
        _headerHeight + top,
      );
    }
    _placed.clear();
  }

  /// Lays out the cells of the row at display [position] and returns its
  /// height.
  ///
  /// Cells of the columns that size rows get the row's known height as
  /// their least height, so a row laid out before gets the same
  /// constraints and its cells keep their layout. A cell taller than that
  /// makes the row taller, and the row's other measuring cells are laid out
  /// again to fill it. Measuring cells are built even when their column is
  /// scrolled out of view ([outOfView]), so a row keeps its height as the
  /// grid scrolls sideways. The other cells take the row's height.
  double _layoutRow(int position, List<int> columns, List<int> outOfView) {
    if (_isGroupRow(position)) {
      final RenderBox? child = buildOrObtainChildFor(
        ChildVicinity(xIndex: 0, yIndex: position + 1),
      );
      if (child != null) {
        child.layout(
          BoxConstraints.tightFor(width: _groupWidth, height: _rowHeight),
        );
        _placed.add((child, -1, position));
      }
      return _rowHeight;
    }
    final List<bool> sizes = _sizesRow;
    bool measures(int c) => c < sizes.length && sizes[c];
    final int yIndex = position + 1;
    final double known = _heights.heightAt(position);
    double height = known;
    _measured.clear();

    void measure(int c) {
      final RenderBox? child = buildOrObtainChildFor(
        ChildVicinity(xIndex: c, yIndex: yIndex),
      );
      if (child == null) return;
      final double w = _columnWidths[c];
      child.layout(
        BoxConstraints(minWidth: w, maxWidth: w, minHeight: known),
        parentUsesSize: true,
      );
      height = math.max(height, child.size.height);
      _measured.add(child);
      _placed.add((child, c, position));
    }

    for (final int c in columns) {
      if (measures(c)) measure(c);
    }
    outOfView.forEach(measure);
    if (height > known) {
      for (final RenderBox child in _measured) {
        if (child.size.height < height) {
          final double w = child.constraints.maxWidth;
          child.layout(
            BoxConstraints(minWidth: w, maxWidth: w, minHeight: height),
            parentUsesSize: true,
          );
        }
      }
    }
    for (final int c in columns) {
      if (measures(c)) continue;
      final RenderBox? child = buildOrObtainChildFor(
        ChildVicinity(xIndex: c, yIndex: yIndex),
      );
      if (child == null) continue;
      child.layout(
        BoxConstraints.tightFor(width: _columnWidths[c], height: height),
      );
      _placed.add((child, c, position));
    }
    _measured.clear();
    return height;
  }

  /// Lays out a group's header row, fixed rows tall, from the grid's start.
  void _placeGroup(int position, double y) {
    final RenderBox? child = buildOrObtainChildFor(
      ChildVicinity(xIndex: 0, yIndex: position + 1),
    );
    if (child == null) return;
    child.layout(
      BoxConstraints.tightFor(width: _groupWidth, height: _rowHeight),
    );
    parentDataOf(child).layoutOffset = Offset(0, y);
  }

  void _place(int column, int yIndex, double x, double y, double height) {
    final RenderBox? child = buildOrObtainChildFor(
      ChildVicinity(xIndex: column, yIndex: yIndex),
    );
    if (child == null) return;
    child.layout(
      BoxConstraints.tightFor(width: _columnWidths[column], height: height),
    );
    parentDataOf(child).layoutOffset = Offset(x, y);
  }

  /// Pinned cells sit over the scrolling ones, and the header and the
  /// frozen rows over the rows that scroll, so a hit goes to the cells of
  /// the region it falls in.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final _Band band = position.dy < _headerHeight
        ? _Band.header
        : position.dy < _headerHeight + _frozenExtent
        ? _Band.frozen
        : _Band.body;
    final double x = _rtl ? viewportDimension.width - position.dx : position.dx;
    final bool inPinned = x < _offsets[_pinned];
    RenderBox? child = firstChild;
    while (child != null) {
      final TwoDimensionalViewportParentData data = parentDataOf(child);
      final ChildVicinity vicinity = data.vicinity;
      if (data.isVisible &&
          _bandOf(vicinity) == band &&
          (_isGroupRow(vicinity.yIndex - 1) ||
              _pinnedChild(vicinity) == inPinned)) {
        final bool hit = result.addWithPaintOffset(
          offset: data.paintOffset,
          position: position,
          hitTest: (BoxHitTestResult result, Offset transformed) =>
              child!.hitTest(result, position: transformed),
        );
        if (hit) return true;
      }
      child = childAfter(child);
    }
    return false;
  }

  static final Paint _fill = Paint();
  final LayerHandle<ClipRectLayer> _bodyClip = LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRectLayer> _scrollingBodyClip =
      LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRectLayer> _frozenClip = LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRectLayer> _scrollingFrozenClip =
      LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRectLayer> _headerClip = LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRectLayer> _scrollingHeaderClip =
      LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    final Size viewport = viewportDimension;
    final double header = _headerHeight;
    final double bodyTop = math.min(viewport.height, header + _frozenExtent);
    final double pinnedWidth = math.min(_offsets[_pinned], viewport.width);
    final double scrollingWidth = math.max(0.0, viewport.width - pinnedWidth);
    final LvGridThemeData theme = _theme;

    _paintRows(
      context,
      offset,
      _Band.body,
      top: bodyTop,
      bottom: viewport.height,
      shift: verticalOffset.pixels,
      clip: _bodyClip,
      scrollingClip: _scrollingBodyClip,
    );
    if (_frozen > 0) {
      _paintRows(
        context,
        offset,
        _Band.frozen,
        top: header,
        bottom: bodyTop,
        shift: 0,
        clip: _frozenClip,
        scrollingClip: _scrollingFrozenClip,
      );
    } else {
      _frozenClip.layer = null;
      _scrollingFrozenClip.layer = null;
    }

    if (header <= 0) {
      _headerClip.layer = null;
      _scrollingHeaderClip.layer = null;
      _paintDrop(context.canvas, offset);
      return;
    }
    _headerClip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTWH(0, 0, viewport.width, header),
      (PaintingContext context, Offset offset) {
        _fill.color = theme.headerColor;
        context.canvas.drawRect(
          Rect.fromLTWH(offset.dx, offset.dy, viewport.width, header),
          _fill,
        );
        _scrollingHeaderClip.layer = context.pushClipRect(
          needsCompositing,
          offset,
          _onScreen(Rect.fromLTWH(pinnedWidth, 0, scrollingWidth, header)),
          (PaintingContext context, Offset offset) {
            _paintCells(context, offset, _Band.header, pinned: false);
            _paintColumnLines(
              context.canvas,
              offset,
              pinned: false,
              top: 0,
              bottom: header,
              tops: _headerLineTops,
            );
            _paintSpanLines(context.canvas, offset, pinned: false);
            _paintFocus(context.canvas, offset, _Band.header, pinned: false);
          },
          oldLayer: _scrollingHeaderClip.layer,
        );
        _paintCells(context, offset, _Band.header, pinned: true);
        final Canvas canvas = context.canvas;
        _paintColumnLines(
          canvas,
          offset,
          pinned: true,
          top: 0,
          bottom: header,
          tops: _headerLineTops,
        );
        _paintSpanLines(canvas, offset, pinned: true);
        if (theme.dividerColor.a > 0) {
          _fill.color = theme.dividerColor;
          canvas.drawRect(
            Rect.fromLTWH(offset.dx, offset.dy + header - 1, viewport.width, 1),
            _fill,
          );
          if (_pinned > 0) {
            canvas.drawRect(
              _onScreen(Rect.fromLTWH(pinnedWidth - 1, 0, 1, header))
                  .shift(offset),
              _fill,
            );
          }
        }
        _paintFocus(canvas, offset, _Band.header, pinned: true);
      },
      oldLayer: _headerClip.layer,
    );
    _paintDrop(context.canvas, offset);
  }

  /// The rows of one [band], frozen or scrolling, clipped to [top] and
  /// [bottom]: stripes, the selection, the cells of the pinned and the
  /// scrolling columns, grid lines, group header rows and the focus ring.
  /// Each row is drawn [shift] above its place in the rows, under the
  /// header. The frozen band ends with a divider.
  void _paintRows(
    PaintingContext context,
    Offset offset,
    _Band band, {
    required double top,
    required double bottom,
    required double shift,
    required LayerHandle<ClipRectLayer> clip,
    required LayerHandle<ClipRectLayer> scrollingClip,
  }) {
    final Size viewport = viewportDimension;
    final double header = _headerHeight;
    final double hPixels = horizontalOffset.pixels;
    final double pinnedWidth = math.min(_offsets[_pinned], viewport.width);
    final double scrollingWidth = math.max(0.0, viewport.width - pinnedWidth);
    final double height = math.max(0.0, bottom - top);
    final bool frozen = band == _Band.frozen;
    final int from = frozen ? 0 : _firstRow;
    final int to = frozen ? _frozen : _rowEnd;
    // Where the columns end on screen, and where the rows end.
    final double contentRight = math.min(
      viewport.width,
      math.max(pinnedWidth, _offsets[_columnCount] - hPixels),
    );
    final double rowsBottom = math.min(
      bottom,
      header + (frozen ? _frozenExtent : _rowsExtent) - shift,
    );
    final LvGridThemeData theme = _theme;

    clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTWH(0, top, viewport.width, height),
      (PaintingContext context, Offset offset) {
        double rowTop(int row) => header + _laidOutTop(row) - shift;
        // Across the columns, from the start edge.
        Rect across(double top, double height) =>
            _onScreen(Rect.fromLTWH(0, top, contentRight, height))
                .shift(offset);
        if (theme.stripeColor.a > 0) {
          _fill.color = theme.stripeColor;
          final Canvas canvas = context.canvas;
          for (int row = from | 1; row < to; row += 2) {
            canvas.drawRect(across(rowTop(row), _laidOutHeight(row)), _fill);
          }
        }
        final bool Function(int position)? selectedAt = _selectedAt;
        if (selectedAt != null && theme.selectionColor.a > 0) {
          _fill.color = theme.selectionColor;
          final Canvas canvas = context.canvas;
          for (int row = from; row < to; row++) {
            if (!selectedAt(row)) continue;
            canvas.drawRect(across(rowTop(row), _laidOutHeight(row)), _fill);
          }
        }
        scrollingClip.layer = context.pushClipRect(
          needsCompositing,
          offset,
          _onScreen(Rect.fromLTWH(pinnedWidth, top, scrollingWidth, height)),
          (PaintingContext context, Offset offset) {
            _paintCells(context, offset, band, pinned: false);
            _paintColumnLines(
              context.canvas,
              offset,
              pinned: false,
              top: top,
              bottom: rowsBottom,
            );
            _paintFocus(context.canvas, offset, band, pinned: false);
          },
          oldLayer: scrollingClip.layer,
        );
        _paintCells(context, offset, band, pinned: true);
        // Painting cells can start a new canvas: fetch it again.
        _paintColumnLines(
          context.canvas,
          offset,
          pinned: true,
          top: top,
          bottom: rowsBottom,
        );
        if (_pinned > 0 && theme.dividerColor.a > 0) {
          _fill.color = theme.dividerColor;
          context.canvas.drawRect(
            _onScreen(
              Rect.fromLTWH(
                pinnedWidth - 1,
                top,
                1,
                math.max(0.0, rowsBottom - top),
              ),
            ).shift(offset),
            _fill,
          );
        }
        _paintGroups(context, offset, band);
        final Canvas canvas = context.canvas;
        if (theme.gridLineColor.a > 0) {
          _fill.color = theme.gridLineColor;
          for (int row = from; row < to; row++) {
            final double rowBottom = rowTop(row) + _laidOutHeight(row);
            canvas.drawRect(across(rowBottom - 1, 1), _fill);
          }
        }
        if (frozen && theme.dividerColor.a > 0) {
          _fill.color = theme.dividerColor;
          canvas.drawRect(
            Rect.fromLTWH(offset.dx, offset.dy + bottom - 1, viewport.width, 1),
            _fill,
          );
        }
        _paintFocus(canvas, offset, band, pinned: true);
      },
      oldLayer: clip.layer,
    );
  }

  /// The line where a dragged column would go, the full height of the
  /// grid, in the focus colour.
  void _paintDrop(Canvas canvas, Offset offset) {
    final double? x = _dropX;
    if (x == null || _theme.focusColor.a == 0) return;
    _fill.color = _theme.focusColor;
    final double height = math.min(
      viewportDimension.height,
      _headerHeight + _rowsExtent - verticalOffset.pixels,
    );
    canvas.drawRect(
      _onScreen(Rect.fromLTWH(x - 1, 0, 2, math.max(0.0, height)))
          .shift(offset),
      _fill,
    );
  }

  static final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  /// The ring around the cell with keyboard focus, when that cell is in the
  /// region being painted: header, frozen rows or rows that scroll, pinned
  /// or scrolling columns.
  void _paintFocus(
    Canvas canvas,
    Offset offset,
    _Band band, {
    required bool pinned,
  }) {
    final int? position = _focusPosition;
    final int column = _focusColumn;
    if (position == null || column < 0 || column >= _columnCount) return;
    if (_bandAt(position) != band) return;
    final bool shown =
        band != _Band.body || (position >= _firstRow && position < _rowEnd);
    final double shift = band == _Band.body ? verticalOffset.pixels : 0;
    if (band != _Band.header && _isGroupRow(position)) {
      // Around the whole row, painted once, over the rows.
      if (!pinned || !shown) return;
      _ring.color = _theme.focusColor;
      canvas.drawRect(
        _onScreen(
          Rect.fromLTWH(
            1,
            _headerHeight + _laidOutTop(position) - shift + 1,
            _groupWidth - 2,
            _laidOutHeight(position) - 2,
          ),
        ).shift(offset),
        _ring,
      );
      return;
    }
    if ((column < _pinned) != pinned) return;
    final double x = pinned
        ? _offsets[column]
        : _offsets[column] - horizontalOffset.pixels;
    final double top;
    final double height;
    if (band == _Band.header) {
      top = _headerTopOf(column);
      height = _headerHeight - top;
    } else {
      if (!shown) return;
      top = _headerHeight + _laidOutTop(position) - shift;
      height = _laidOutHeight(position);
    }
    _ring.color = _theme.focusColor;
    canvas.drawRect(
      _onScreen(
        Rect.fromLTWH(x + 1, top + 1, _columnWidths[column] - 2, height - 2),
      ).shift(offset),
      _ring,
    );
  }

  void _paintCells(
    PaintingContext context,
    Offset offset,
    _Band band, {
    required bool pinned,
  }) {
    RenderBox? child = firstChild;
    while (child != null) {
      final TwoDimensionalViewportParentData data = parentDataOf(child);
      final ChildVicinity vicinity = data.vicinity;
      if (data.isVisible &&
          _bandOf(vicinity) == band &&
          _pinnedChild(vicinity) == pinned &&
          !_isGroupRow(vicinity.yIndex - 1)) {
        context.paintChild(child, offset + data.paintOffset!);
      }
      child = childAfter(child);
    }
  }

  /// Group header rows of one band, over its cells, lines and divider.
  void _paintGroups(PaintingContext context, Offset offset, _Band band) {
    if (_order == null) return;
    RenderBox? child = firstChild;
    while (child != null) {
      final TwoDimensionalViewportParentData data = parentDataOf(child);
      if (data.isVisible &&
          _isGroupRow(data.vicinity.yIndex - 1) &&
          _bandOf(data.vicinity) == band) {
        context.paintChild(child, offset + data.paintOffset!);
      }
      child = childAfter(child);
    }
  }

  /// The grid lines at the end edge of each pinned or scrolling column,
  /// from [top], or per column from [tops].
  void _paintColumnLines(
    Canvas canvas,
    Offset offset, {
    required bool pinned,
    required double top,
    required double bottom,
    List<double>? tops,
  }) {
    if (_theme.gridLineColor.a == 0 || bottom <= top) return;
    _fill.color = _theme.gridLineColor;
    final int from = pinned ? 0 : _firstColumn;
    final int to = pinned ? _pinned - 1 : _lastColumn;
    final double shift = pinned ? 0 : horizontalOffset.pixels;
    for (int c = from; c <= to; c++) {
      // The line after the last pinned column is the divider's place.
      if (pinned && c == _pinned - 1) continue;
      final double end = _offsets[c + 1] - shift;
      final double from = tops == null ? top : tops[c];
      canvas.drawRect(
        _onScreen(Rect.fromLTWH(end - 1, from, 1, bottom - from)).shift(offset),
        _fill,
      );
    }
  }

  /// The grid line under each pinned or scrolling group header.
  void _paintSpanLines(Canvas canvas, Offset offset, {required bool pinned}) {
    if (_theme.gridLineColor.a == 0 || _headerSpans.isEmpty) return;
    _fill.color = _theme.gridLineColor;
    final double shift = pinned ? 0 : horizontalOffset.pixels;
    for (final _HeaderSpan span in _headerSpans) {
      if (span.last >= _columnCount || (span.first < _pinned) != pinned) {
        continue;
      }
      final double left = _offsets[span.first] - shift;
      canvas.drawRect(
        _onScreen(
          Rect.fromLTWH(
            left,
            (span.level + 1) * _headerRowHeight - 1,
            _offsets[span.last + 1] - _offsets[span.first],
            1,
          ),
        ).shift(offset),
        _fill,
      );
    }
  }

  @override
  void dispose() {
    _bodyClip.layer = null;
    _scrollingBodyClip.layer = null;
    _frozenClip.layer = null;
    _scrollingFrozenClip.layer = null;
    _headerClip.layer = null;
    _scrollingHeaderClip.layer = null;
    super.dispose();
  }
}

/// The bands of the grid's viewport, from the top.
enum _Band { header, frozen, body }
