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
  });

  final RowExtents extents;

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
      ..extents = extents;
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
  });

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

    while (row < count) {
      if (contentY >= vPixels + correction + bodyHeight + _cacheExtent) break;
      final int yIndex = row + 1;
      double extent;
      if (measure) {
        double tallest = kRowHeight;
        void layoutCell(int column, double x) {
          final RenderBox? child = buildOrObtainChildFor(
            ChildVicinity(xIndex: column, yIndex: yIndex),
          );
          if (child == null) return;
          child.layout(
            const BoxConstraints.tightFor(width: kColumnWidth),
            parentUsesSize: true,
          );
          tallest = math.max(tallest, child.size.height);
          _placed.add((child, x, contentY));
        }

        layoutCell(0, 0);
        for (int column = firstColumn; column <= lastColumn; column++) {
          layoutCell(column, column * kColumnWidth - hPixels);
        }
        extent = tallest;
        final double delta = _extents.setExtent(row, extent);
        if (row < anchor) correction += delta;
      } else {
        extent = _extents.extentOf(row);
        final BoxConstraints tight = BoxConstraints.tightFor(
          width: kColumnWidth,
          height: extent,
        );
        void layoutCell(int column, double x) {
          final RenderBox? child = buildOrObtainChildFor(
            ChildVicinity(xIndex: column, yIndex: yIndex),
          );
          if (child == null) return;
          child.layout(tight);
          _placed.add((child, x, contentY));
        }

        layoutCell(0, 0);
        for (int column = firstColumn; column <= lastColumn; column++) {
          layoutCell(column, column * kColumnWidth - hPixels);
        }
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
          (PaintingContext context, Offset offset) =>
              _paintCells(context, offset, header: false, pinned: false),
          oldLayer: _scrollingClip.layer,
        );
        _paintCells(context, offset, header: false, pinned: true);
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

  @override
  void dispose() {
    _bodyClip.layer = null;
    _scrollingClip.layer = null;
    _headerClip.layer = null;
    super.dispose();
  }
}
