part of 'data_grid.dart';

/// The grid's viewport, on the framework's `RenderTwoDimensionalViewport`
/// (ADR-0003).
///
/// A layout pass touches only the rows and columns inside the viewport and
/// its cache area. With fixed row heights, row geometry is arithmetic, so a
/// 1M-row grid costs the same per frame as a 100-row one. Column edges are
/// prefix sums, searched by bisection.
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
  }) {
    _computeOffsets();
  }

  /// The same cache area as `RenderAbstractViewport.defaultCacheExtent`.
  static const double _cacheExtent = RenderAbstractViewport.defaultCacheExtent;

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
    if (value.pending != 0) markNeedsLayout();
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

    final double maxVertical = math.max(
      0.0,
      _rowCount * _rowHeight + _headerHeight - viewport.height,
    );

    // Rows inserted or removed above the first row on screen move it; the
    // controller asked to keep it in place. When the data shrinks, a
    // position past the new end jumps to it, rather than springing back as
    // after an overscroll.
    final double shift = _anchor.take();
    double correction = shift;
    if (shift != 0 || _rowCount < _laidOutRowCount) {
      final double pixels = verticalOffset.pixels;
      correction = (pixels + shift).clamp(0.0, maxVertical) - pixels;
    }
    if (correction != 0) verticalOffset.correctBy(correction);
    _laidOutRowCount = _rowCount;

    // Content dimensions before the rows are chosen, so the position has
    // taken any correction.
    final double maxHorizontal = math.max(
      0.0,
      _offsets[_columnCount] - viewport.width,
    );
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

    final int pinned = _pinned;
    final double pinnedWidth = _offsets[pinned];
    final double hPixels = horizontalOffset.pixels;
    final double vPixels = verticalOffset.pixels;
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

    // Rows that reach into the viewport or the cache area.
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

    for (int row = firstRow; row < rowEnd; row++) {
      final double y = _headerHeight + row * _rowHeight - vPixels;
      for (int c = firstColumn; c <= lastColumn; c++) {
        _place(c, row + 1, _offsets[c] - hPixels, y, _rowHeight);
      }
      for (int c = 0; c < pinned; c++) {
        _place(c, row + 1, _offsets[c], y, _rowHeight);
      }
    }
    if (_headerHeight > 0) {
      for (int c = firstColumn; c <= lastColumn; c++) {
        _place(c, 0, _offsets[c] - hPixels, 0, _headerHeight);
      }
      for (int c = 0; c < pinned; c++) {
        _place(c, 0, _offsets[c], 0, _headerHeight);
      }
    }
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
          (vicinity.xIndex < _pinned) == inPinned) {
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
      header + _rowCount * _rowHeight - vPixels,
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
                offset.dy + header + row * _rowHeight - vPixels,
                contentRight,
                _rowHeight,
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
          },
          oldLayer: _scrollingBodyClip.layer,
        );
        _paintCells(context, offset, header: false, pinned: true);
        // Painting cells can start a new canvas: fetch it again.
        final Canvas canvas = context.canvas;
        _paintColumnLines(
          canvas,
          offset,
          pinned: true,
          top: header,
          bottom: rowsBottom,
        );
        if (theme.gridLineColor.a > 0) {
          _fill.color = theme.gridLineColor;
          for (int row = _firstRow; row < _rowEnd; row++) {
            final double bottom =
                header + (row + 1) * _rowHeight - vPixels + offset.dy;
            canvas.drawRect(
              Rect.fromLTWH(offset.dx, bottom - 1, contentRight, 1),
              _fill,
            );
          }
        }
        if (_pinned > 0 && theme.dividerColor.a > 0) {
          _fill.color = theme.dividerColor;
          canvas.drawRect(
            Rect.fromLTWH(
              offset.dx + pinnedWidth - 1,
              offset.dy + header,
              1,
              math.max(0.0, rowsBottom - header),
            ),
            _fill,
          );
        }
      },
      oldLayer: _bodyClip.layer,
    );

    if (header <= 0) {
      _headerClip.layer = null;
      _scrollingHeaderClip.layer = null;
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
      },
      oldLayer: _headerClip.layer,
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
          (vicinity.xIndex < _pinned) == pinned) {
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
