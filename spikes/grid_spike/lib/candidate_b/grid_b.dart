import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../data.dart';
import '../grid_config.dart';
import 'row_extents.dart';

/// Candidate B: a grid on the framework's own `TwoDimensionalViewport`.
///
/// Only rows inside the viewport and cache area are touched in a layout pass.
/// Row geometry comes from [RowExtents], so a 1M-row grid costs the same per
/// frame as a 100-row one. In content-sized mode, each visible row is laid out
/// loosely and its tallest cell sets the row's extent.
///
/// Spike limits: one pinned header row and one pinned column, left-to-right
/// and top-to-bottom only, fixed column widths, and measured extents that
/// belong to display positions (a new row order resets them).
class GridB extends TwoDimensionalScrollView {
  GridB({super.key, required this.config, required this.extents})
    : super(
        verticalDetails: ScrollableDetails.vertical(
          controller: config.vertical,
        ),
        horizontalDetails: ScrollableDetails.horizontal(
          controller: config.horizontal,
        ),
        delegate: TwoDimensionalChildBuilderDelegate(
          maxXIndex: kColumnCount - 1,
          maxYIndex: kRowCount,
          addRepaintBoundaries:
              config.cellMode == CellMode.text ||
              config.cellMode == CellMode.leafBoundary,
          builder: (BuildContext context, ChildVicinity vicinity) =>
              config.buildCell(vicinity.yIndex, vicinity.xIndex),
        ),
      );

  final GridConfig config;
  final RowExtents extents;

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset verticalOffset,
    ViewportOffset horizontalOffset,
  ) {
    return _GridBViewport(
      verticalOffset: verticalOffset,
      verticalAxisDirection: AxisDirection.down,
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: AxisDirection.right,
      delegate: delegate,
      mainAxis: mainAxis,
      clipBehavior: clipBehavior,
      extents: extents,
      data: config.data,
      canvasCells: config.cellMode == CellMode.canvas,
    );
  }
}

class _GridBViewport extends TwoDimensionalViewport {
  const _GridBViewport({
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.delegate,
    required super.mainAxis,
    super.clipBehavior,
    required this.extents,
    required this.data,
    required this.canvasCells,
  });

  final RowExtents extents;
  final SpikeData data;
  final bool canvasCells;

  @override
  RenderGridB createRenderObject(BuildContext context) {
    return RenderGridB(
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: horizontalAxisDirection,
      verticalOffset: verticalOffset,
      verticalAxisDirection: verticalAxisDirection,
      delegate: delegate,
      mainAxis: mainAxis,
      childManager: context as TwoDimensionalChildManager,
      clipBehavior: clipBehavior,
      extents: extents,
      data: data,
      canvasCells: canvasCells,
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderGridB renderObject) {
    renderObject
      ..horizontalOffset = horizontalOffset
      ..horizontalAxisDirection = horizontalAxisDirection
      ..verticalOffset = verticalOffset
      ..verticalAxisDirection = verticalAxisDirection
      ..mainAxis = mainAxis
      ..delegate = delegate
      ..clipBehavior = clipBehavior
      ..extents = extents
      ..data = data;
  }
}

/// A row that was laid out this pass: its y index, top on screen, extent.
typedef _RowSlot = ({int yIndex, double top, double extent});

class RenderGridB extends RenderTwoDimensionalViewport {
  RenderGridB({
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.delegate,
    required super.mainAxis,
    required super.childManager,
    super.clipBehavior,
    required this._extents,
    required this._data,
    required this.canvasCells,
  });

  /// Canvas mode: data cells are never built as widgets; the grid lays out
  /// and paints their text itself (`CellMode.canvas`).
  final bool canvasCells;

  SpikeData get data => _data;
  SpikeData _data;
  set data(SpikeData value) {
    if (identical(value, _data)) return;
    _data = value;
    markNeedsLayout();
  }

  /// Canvas mode: text painters for the visible cells, keyed by data row and
  /// column, so a new row order or a scroll reuses what is still on screen.
  Map<int, TextPainter> _painters = <int, TextPainter>{};
  Map<int, TextPainter> _previousPainters = <int, TextPainter>{};
  final List<(TextPainter, double, double, bool)> _painted =
      <(TextPainter, double, double, bool)>[];

  TextPainter _painterFor(int dataRow, int column, bool wrap) {
    final int key = dataRow * kColumnCount + column;
    TextPainter? painter = _painters[key] ?? _previousPainters.remove(key);
    painter ??= TextPainter(
      text: TextSpan(text: cellText(dataRow, column), style: kCellStyle),
      textDirection: TextDirection.ltr,
      maxLines: wrap ? null : 1,
      ellipsis: wrap ? null : '\u2026',
    )..layout(maxWidth: kColumnWidth - 16);
    _painters[key] = painter;
    return painter;
  }

  /// The text of every cell painted in canvas mode; for tests.
  Iterable<String> get debugCanvasTexts =>
      _painted.map((e) => (e.$1.text! as TextSpan).text!);

  /// Same as `RenderAbstractViewport.defaultCacheExtent`, which TableView uses.
  static const double _cacheExtent = 250;

  RowExtents get extents => _extents;
  RowExtents _extents;
  set extents(RowExtents value) {
    if (identical(value, _extents)) return;
    _extents = value;
    markNeedsLayout();
  }

  final List<_RowSlot> _rows = <_RowSlot>[];
  final List<(RenderBox, double, double)> _placed =
      <(RenderBox, double, double)>[];

  @override
  void layoutChildSequence() {
    final Size viewport = viewportDimension;
    final double hPixels = horizontalOffset.pixels;
    final double bodyHeight = math.max(0.0, viewport.height - kHeaderHeight);
    const double pinnedWidth = kColumnWidth;

    // Scrolling columns that reach into the viewport or cache area.
    final int firstColumn = math.max(
      1,
      ((hPixels + pinnedWidth - _cacheExtent) / kColumnWidth).floor(),
    );
    final int lastColumn = math.min(
      kColumnCount - 1,
      ((hPixels + viewport.width + _cacheExtent) / kColumnWidth).floor(),
    );

    final bool measure = _extents.measuresContent;
    final double vPixels = verticalOffset.pixels;
    final int count = _extents.count;
    int row = _extents.rowAt(math.max(0.0, vPixels - _cacheExtent));
    // Rows above the anchor that change extent shift the anchor; the scroll
    // offset is corrected by the same amount so the anchor stays put.
    final int anchor = _extents.rowAt(math.max(0.0, vPixels));
    double contentY = _extents.offsetOf(row);
    double correction = 0;
    _rows.clear();
    _placed.clear();
    _painted.clear();
    if (canvasCells) {
      _previousPainters = _painters;
      _painters = <int, TextPainter>{};
    }

    while (row < count) {
      if (contentY >= vPixels + correction + bodyHeight + _cacheExtent) break;
      final int yIndex = row + 1;
      final int dataRow = _data.order[row];
      final double fixedExtent = _extents.extentOf(row);
      final BoxConstraints constraints = measure
          ? const BoxConstraints.tightFor(width: kColumnWidth)
          : BoxConstraints.tightFor(width: kColumnWidth, height: fixedExtent);
      double tallest = kRowHeight;
      void layoutCell(int column, double x) {
        if (canvasCells) {
          final TextPainter painter = _painterFor(dataRow, column, measure);
          tallest = math.max(
            tallest,
            painter.height + 2 * kCellVerticalPadding,
          );
          _painted.add((painter, x, contentY, column == 0));
          return;
        }
        final RenderBox? child = buildOrObtainChildFor(
          ChildVicinity(xIndex: column, yIndex: yIndex),
        );
        if (child == null) return;
        child.layout(constraints, parentUsesSize: measure);
        if (measure) tallest = math.max(tallest, child.size.height);
        _placed.add((child, x, contentY));
      }

      layoutCell(0, 0);
      for (int column = firstColumn; column <= lastColumn; column++) {
        layoutCell(column, column * kColumnWidth - hPixels);
      }
      final double extent;
      if (measure) {
        extent = tallest;
        final double delta = _extents.setExtent(row, extent);
        if (row < anchor) correction += delta;
      } else {
        extent = fixedExtent;
      }
      _rows.add((yIndex: yIndex, top: contentY, extent: extent));
      contentY += extent;
      row++;
    }

    if (correction != 0) {
      verticalOffset.correctBy(correction);
    }
    final double pixels = verticalOffset.pixels;
    for (final (RenderBox child, double x, double y) in _placed) {
      parentDataOf(child).layoutOffset = Offset(x, kHeaderHeight + y - pixels);
    }
    for (int i = 0; i < _painted.length; i++) {
      final (TextPainter p, double x, double y, bool pinned) = _painted[i];
      _painted[i] = (p, x, kHeaderHeight + y - pixels, pinned);
    }
    if (canvasCells) {
      for (final TextPainter p in _previousPainters.values) {
        p.dispose();
      }
      _previousPainters = <int, TextPainter>{};
    }
    for (int i = 0; i < _rows.length; i++) {
      final _RowSlot slot = _rows[i];
      _rows[i] = (
        yIndex: slot.yIndex,
        top: kHeaderHeight + slot.top - pixels,
        extent: slot.extent,
      );
    }
    _placed.clear();

    // Header row: pinned vertically; its first cell is pinned both ways.
    const BoxConstraints headerConstraints = BoxConstraints.tightFor(
      width: kColumnWidth,
      height: kHeaderHeight,
    );
    void layoutHeader(int column, double x) {
      final RenderBox? child = buildOrObtainChildFor(
        ChildVicinity(xIndex: column, yIndex: 0),
      );
      if (child == null) return;
      child.layout(headerConstraints);
      parentDataOf(child).layoutOffset = Offset(x, 0);
    }

    layoutHeader(0, 0);
    for (int column = firstColumn; column <= lastColumn; column++) {
      layoutHeader(column, column * kColumnWidth - hPixels);
    }

    verticalOffset.applyContentDimensions(
      0,
      math.max(0.0, _extents.total + kHeaderHeight - viewport.height),
    );
    horizontalOffset.applyContentDimensions(
      0,
      math.max(0.0, kColumnWidth * kColumnCount - viewport.width),
    );
  }

  static final Paint _stripePaint = Paint()..color = kStripeColor;
  static final Paint _headerPaint = Paint()..color = kHeaderColor;
  final LayerHandle<ClipRectLayer> _bodyClip = LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRectLayer> _scrollingClip =
      LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRectLayer> _headerClip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    if (firstChild == null) return;
    final Size viewport = viewportDimension;
    final double bodyHeight = math.max(0.0, viewport.height - kHeaderHeight);
    final double scrollingWidth = math.max(0.0, viewport.width - kColumnWidth);

    _bodyClip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTWH(0, kHeaderHeight, viewport.width, bodyHeight),
      (PaintingContext context, Offset offset) {
        final Canvas canvas = context.canvas;
        for (final _RowSlot slot in _rows) {
          if (slot.yIndex.isEven) {
            canvas.drawRect(
              Rect.fromLTWH(
                offset.dx,
                offset.dy + slot.top,
                viewport.width,
                slot.extent,
              ),
              _stripePaint,
            );
          }
        }
        _scrollingClip.layer = context.pushClipRect(
          needsCompositing,
          offset,
          Rect.fromLTWH(
            kColumnWidth,
            kHeaderHeight,
            scrollingWidth,
            bodyHeight,
          ),
          (PaintingContext context, Offset offset) {
            _paintCells(context, offset, header: false, pinned: false);
            _paintText(context.canvas, offset, pinned: false);
          },
          oldLayer: _scrollingClip.layer,
        );
        _paintCells(context, offset, header: false, pinned: true);
        _paintText(context.canvas, offset, pinned: true);
      },
      oldLayer: _bodyClip.layer,
    );

    context.canvas.drawRect(
      Rect.fromLTWH(offset.dx, offset.dy, viewport.width, kHeaderHeight),
      _headerPaint,
    );
    _headerClip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTWH(kColumnWidth, 0, scrollingWidth, kHeaderHeight),
      (PaintingContext context, Offset offset) =>
          _paintCells(context, offset, header: true, pinned: false),
      oldLayer: _headerClip.layer,
    );
    _paintCells(context, offset, header: true, pinned: true);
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
      if ((vicinity.yIndex == 0) == header &&
          (vicinity.xIndex == 0) == pinned &&
          data.isVisible) {
        context.paintChild(child, offset + data.paintOffset!);
      }
      child = childAfter(child);
    }
  }

  void _paintText(Canvas canvas, Offset offset, {required bool pinned}) {
    for (final (TextPainter p, double x, double y, bool isPinned) in _painted) {
      if (isPinned != pinned) continue;
      p.paint(canvas, offset + Offset(x + 8, y + kCellVerticalPadding));
    }
  }

  @override
  void dispose() {
    for (final TextPainter p in _painters.values) {
      p.dispose();
    }
    _bodyClip.layer = null;
    _scrollingClip.layer = null;
    _headerClip.layer = null;
    super.dispose();
  }
}
