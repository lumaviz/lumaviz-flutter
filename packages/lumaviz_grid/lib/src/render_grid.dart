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
/// `yIndex` is 0 for the header row and `row + 1` for data rows.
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
    required this._pinnedColumns,
    required this._theme,
    required this._anchor,
    required this._rowSizing,
    required this._sizesRow,
    required this._heights,
    required this._order,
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

  double get headerHeight => _headerHeight;
  double _headerHeight;
  set headerHeight(double value) {
    if (value == _headerHeight) return;
    _headerHeight = value;
    markNeedsLayout();
  }

  int get pinnedColumns => _pinnedColumns;
  int _pinnedColumns;
  set pinnedColumns(int value) {
    if (value == _pinnedColumns) return;
    _pinnedColumns = value;
    markNeedsLayout();
  }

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
  /// viewport's left edge, or `null` while no column is dragged.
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
    final double top = verticalOffset.pixels;
    final double bottom =
        top + math.max(0.0, viewportDimension.height - _headerHeight);
    for (
      int position = _rowAt(top);
      position < _rowCount && _rowTop(position) < bottom;
      position++
    ) {
      if (_isGroupRow(position)) continue;
      final RenderBox? cell = getChildFor(
        ChildVicinity(xIndex: column, yIndex: position + 1),
      );
      if (cell == null) continue;
      widest = math.max(widest, cell.getMaxIntrinsicWidth(double.infinity));
    }
    return widest;
  }

  bool get _content => _rowSizing == LvGridRowSizing.content;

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

  // What the last layout pass placed, for painting.
  late int _laidOutRowCount = _rowCount;
  int _firstRow = 0;
  int _rowEnd = 0;
  int _firstColumn = 0;
  int _lastColumn = -1;

  /// With content-sized rows: the tops of rows [_firstRow] to [_rowEnd]
  /// from the top of row 0, and the bottom of the last.
  List<double> _tops = const <double>[0];

  // The first row on screen at the end of the last layout, how far into it
  // the position was, and the position: rows inserted or removed above it
  // keep it in place.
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
  double _laidOutTop(int row) =>
      _content ? _tops[row - _firstRow] : row * _rowHeight;

  /// Height of the row at display [row], as last laid out.
  double _laidOutHeight(int row) => _content
      ? _tops[row - _firstRow + 1] - _tops[row - _firstRow]
      : _rowHeight;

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
      target = _rowTop(first) + _anchorInto + (pixels - _anchorPixels);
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
        hPixels + pinnedWidth - _cacheExtent,
        pinned,
      );
      lastColumn = _lastColumnStartingBefore(
        hPixels + viewport.width + _cacheExtent,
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
        _place(c, 0, _offsets[c] - hPixels, 0, _headerHeight);
      }
      for (int c = 0; c < pinned; c++) {
        _place(c, 0, _offsets[c], 0, _headerHeight);
      }
    }

    final double v = verticalOffset.pixels;
    _anchorRow = _rowAt(v);
    _anchorInto = v - _rowTop(_anchorRow);
    _anchorPixels = v;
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

  /// Rows that reach into the viewport or the cache area, all
  /// [_rowHeight] tall.
  void _layoutFixedRows(double hPixels, double bodyHeight) {
    final double vPixels = verticalOffset.pixels;
    int firstRow = 0;
    int rowEnd = 0;
    if (_rowCount > 0 && _columnCount > 0) {
      rowEnd = math.min(
        _rowCount,
        ((vPixels + bodyHeight + _cacheExtent) / _rowHeight).ceil(),
      );
      firstRow = math.min(
        rowEnd,
        math.max(0, ((vPixels - _cacheExtent) / _rowHeight).floor()),
      );
    }
    _firstRow = firstRow;
    _rowEnd = rowEnd;

    final int pinned = _pinned;
    for (int row = firstRow; row < rowEnd; row++) {
      final double y = _headerHeight + row * _rowHeight - vPixels;
      if (_isGroupRow(row)) {
        _placeGroup(row, y);
        continue;
      }
      for (int c = _firstColumn; c <= _lastColumn; c++) {
        _place(c, row + 1, _offsets[c] - hPixels, y, _rowHeight);
      }
      for (int c = 0; c < pinned; c++) {
        _place(c, row + 1, _offsets[c], y, _rowHeight);
      }
    }
  }

  // Scratch lists for a content-sized layout pass.
  final List<RenderBox> _measured = <RenderBox>[];
  final List<(RenderBox, int, int)> _placed = <(RenderBox, int, int)>[];

  /// Rows that reach into the viewport or the cache area, each as tall as
  /// its tallest cell in the columns that size rows.
  ///
  /// Rows above the first one on screen that change height move the
  /// position by as much, so what's on screen stays put. Scrolled to the
  /// end, rows are laid out from the last one up, and the grid stays at
  /// the end as they grow.
  void _layoutContentRows(
    double hPixels,
    double bodyHeight, {
    required bool stickToEnd,
  }) {
    final _RowHeights heights = _heights;
    final int pinned = _pinned;
    _placed.clear();
    if (_rowCount == 0 || _columnCount == 0) {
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

    if (stickToEnd) {
      int position = _rowCount - 1;
      double filled = 0;
      while (position >= 0 && filled < bodyHeight + _cacheExtent) {
        final double height = _layoutRow(position, columns, outOfView);
        heights.setHeight(position, height);
        filled += height;
        position--;
      }
      _firstRow = position + 1;
      _rowEnd = _rowCount;
      final double end = math.max(0.0, heights.total - bodyHeight);
      verticalOffset.correctBy(end - verticalOffset.pixels);
    } else {
      final double vPixels = verticalOffset.pixels;
      int position = heights.positionAt(math.max(0.0, vPixels - _cacheExtent));
      final int anchor = heights.positionAt(math.max(0.0, vPixels));
      double top = heights.offsetOf(position);
      double correction = 0;
      _firstRow = position;
      while (position < _rowCount &&
          top < vPixels + correction + bodyHeight + _cacheExtent) {
        final double height = _layoutRow(position, columns, outOfView);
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
      parentDataOf(child).layoutOffset = Offset(
        c < 0
            ? 0 // a group's header row
            : c < pinned
            ? _offsets[c]
            : _offsets[c] - hPixels,
        _headerHeight + tops[p - _firstRow] - vPixels,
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

  /// Pinned cells sit over the scrolling ones, and the header over the
  /// rows, so a hit goes to the cells of the region it falls in.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final bool inHeader = position.dy < _headerHeight;
    final bool inPinned = position.dx < _offsets[_pinned];
    RenderBox? child = firstChild;
    while (child != null) {
      final TwoDimensionalViewportParentData data = parentDataOf(child);
      final ChildVicinity vicinity = data.vicinity;
      if (data.isVisible &&
          (vicinity.yIndex == 0) == inHeader &&
          (_isGroupRow(vicinity.yIndex - 1) ||
              (vicinity.xIndex < _pinned) == inPinned)) {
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
  final LayerHandle<ClipRectLayer> _headerClip = LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRectLayer> _scrollingHeaderClip =
      LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    final Size viewport = viewportDimension;
    final double header = _headerHeight;
    final double bodyHeight = math.max(0.0, viewport.height - header);
    final double hPixels = horizontalOffset.pixels;
    final double vPixels = verticalOffset.pixels;
    final double pinnedWidth = math.min(_offsets[_pinned], viewport.width);
    final double scrollingWidth = math.max(0.0, viewport.width - pinnedWidth);
    // Where the columns end on screen, and where the rows end.
    final double contentRight = math.min(
      viewport.width,
      math.max(pinnedWidth, _offsets[_columnCount] - hPixels),
    );
    final double rowsBottom = math.min(
      header + bodyHeight,
      header + _rowsExtent - vPixels,
    );
    final LvGridThemeData theme = _theme;

    _bodyClip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTWH(0, header, viewport.width, bodyHeight),
      (PaintingContext context, Offset offset) {
        if (theme.stripeColor.a > 0) {
          _fill.color = theme.stripeColor;
          final Canvas canvas = context.canvas;
          for (int row = _firstRow | 1; row < _rowEnd; row += 2) {
            canvas.drawRect(
              Rect.fromLTWH(
                offset.dx,
                offset.dy + header + _laidOutTop(row) - vPixels,
                contentRight,
                _laidOutHeight(row),
              ),
              _fill,
            );
          }
        }
        final bool Function(int position)? selectedAt = _selectedAt;
        if (selectedAt != null && theme.selectionColor.a > 0) {
          _fill.color = theme.selectionColor;
          final Canvas canvas = context.canvas;
          for (int row = _firstRow; row < _rowEnd; row++) {
            if (!selectedAt(row)) continue;
            canvas.drawRect(
              Rect.fromLTWH(
                offset.dx,
                offset.dy + header + _laidOutTop(row) - vPixels,
                contentRight,
                _laidOutHeight(row),
              ),
              _fill,
            );
          }
        }
        _scrollingBodyClip.layer = context.pushClipRect(
          needsCompositing,
          offset,
          Rect.fromLTWH(pinnedWidth, header, scrollingWidth, bodyHeight),
          (PaintingContext context, Offset offset) {
            _paintCells(context, offset, header: false, pinned: false);
            _paintColumnLines(
              context.canvas,
              offset,
              pinned: false,
              top: header,
              bottom: rowsBottom,
            );
            _paintFocus(context.canvas, offset, header: false, pinned: false);
          },
          oldLayer: _scrollingBodyClip.layer,
        );
        _paintCells(context, offset, header: false, pinned: true);
        // Painting cells can start a new canvas: fetch it again.
        _paintColumnLines(
          context.canvas,
          offset,
          pinned: true,
          top: header,
          bottom: rowsBottom,
        );
        if (_pinned > 0 && theme.dividerColor.a > 0) {
          _fill.color = theme.dividerColor;
          context.canvas.drawRect(
            Rect.fromLTWH(
              offset.dx + pinnedWidth - 1,
              offset.dy + header,
              1,
              math.max(0.0, rowsBottom - header),
            ),
            _fill,
          );
        }
        _paintGroups(context, offset);
        final Canvas canvas = context.canvas;
        if (theme.gridLineColor.a > 0) {
          _fill.color = theme.gridLineColor;
          for (int row = _firstRow; row < _rowEnd; row++) {
            final double bottom =
                header +
                _laidOutTop(row) +
                _laidOutHeight(row) -
                vPixels +
                offset.dy;
            canvas.drawRect(
              Rect.fromLTWH(offset.dx, bottom - 1, contentRight, 1),
              _fill,
            );
          }
        }
        _paintFocus(canvas, offset, header: false, pinned: true);
      },
      oldLayer: _bodyClip.layer,
    );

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
          Rect.fromLTWH(pinnedWidth, 0, scrollingWidth, header),
          (PaintingContext context, Offset offset) {
            _paintCells(context, offset, header: true, pinned: false);
            _paintColumnLines(
              context.canvas,
              offset,
              pinned: false,
              top: 0,
              bottom: header,
            );
            _paintFocus(context.canvas, offset, header: true, pinned: false);
          },
          oldLayer: _scrollingHeaderClip.layer,
        );
        _paintCells(context, offset, header: true, pinned: true);
        final Canvas canvas = context.canvas;
        _paintColumnLines(canvas, offset, pinned: true, top: 0, bottom: header);
        if (theme.dividerColor.a > 0) {
          _fill.color = theme.dividerColor;
          canvas.drawRect(
            Rect.fromLTWH(offset.dx, offset.dy + header - 1, viewport.width, 1),
            _fill,
          );
          if (_pinned > 0) {
            canvas.drawRect(
              Rect.fromLTWH(offset.dx + pinnedWidth - 1, offset.dy, 1, header),
              _fill,
            );
          }
        }
        _paintFocus(canvas, offset, header: true, pinned: true);
      },
      oldLayer: _headerClip.layer,
    );
    _paintDrop(context.canvas, offset);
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
      Rect.fromLTWH(offset.dx + x - 1, offset.dy, 2, math.max(0.0, height)),
      _fill,
    );
  }

  static final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  /// The ring around the cell with keyboard focus, when that cell is in the
  /// region being painted: header or body, pinned or scrolling.
  void _paintFocus(
    Canvas canvas,
    Offset offset, {
    required bool header,
    required bool pinned,
  }) {
    final int? position = _focusPosition;
    final int column = _focusColumn;
    if (position == null || column < 0 || column >= _columnCount) return;
    if ((position < 0) != header) return;
    if (!header && _isGroupRow(position)) {
      // Around the whole row, painted once, over the body.
      if (!pinned || position < _firstRow || position >= _rowEnd) return;
      _ring.color = _theme.focusColor;
      canvas.drawRect(
        Rect.fromLTWH(
          offset.dx + 1,
          offset.dy +
              _headerHeight +
              _laidOutTop(position) -
              verticalOffset.pixels +
              1,
          _groupWidth - 2,
          _laidOutHeight(position) - 2,
        ),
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
    if (header) {
      top = 0;
      height = _headerHeight;
    } else {
      if (position < _firstRow || position >= _rowEnd) return;
      top = _headerHeight + _laidOutTop(position) - verticalOffset.pixels;
      height = _laidOutHeight(position);
    }
    _ring.color = _theme.focusColor;
    canvas.drawRect(
      Rect.fromLTWH(
        offset.dx + x + 1,
        offset.dy + top + 1,
        _columnWidths[column] - 2,
        height - 2,
      ),
      _ring,
    );
  }

  void _paintCells(
    PaintingContext context,
    Offset offset, {
    required bool header,
    required bool pinned,
  }) {
    RenderBox? child = firstChild;
    while (child != null) {
      final TwoDimensionalViewportParentData data = parentDataOf(child);
      final ChildVicinity vicinity = data.vicinity;
      if (data.isVisible &&
          (vicinity.yIndex == 0) == header &&
          (vicinity.xIndex < _pinned) == pinned &&
          !_isGroupRow(vicinity.yIndex - 1)) {
        context.paintChild(child, offset + data.paintOffset!);
      }
      child = childAfter(child);
    }
  }

  /// Group header rows, over the cells, lines and divider of the body.
  void _paintGroups(PaintingContext context, Offset offset) {
    if (_order == null) return;
    RenderBox? child = firstChild;
    while (child != null) {
      final TwoDimensionalViewportParentData data = parentDataOf(child);
      if (data.isVisible && _isGroupRow(data.vicinity.yIndex - 1)) {
        context.paintChild(child, offset + data.paintOffset!);
      }
      child = childAfter(child);
    }
  }

  /// The grid lines at the end edge of each pinned or scrolling column.
  void _paintColumnLines(
    Canvas canvas,
    Offset offset, {
    required bool pinned,
    required double top,
    required double bottom,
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
      canvas.drawRect(
        Rect.fromLTWH(offset.dx + end - 1, offset.dy + top, 1, bottom - top),
        _fill,
      );
    }
  }

  @override
  void dispose() {
    _bodyClip.layer = null;
    _scrollingBodyClip.layer = null;
    _headerClip.layer = null;
    _scrollingHeaderClip.layer = null;
    super.dispose();
  }
}
