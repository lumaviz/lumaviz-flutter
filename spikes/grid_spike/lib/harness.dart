import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'candidate_a.dart';
import 'candidate_b/grid_b.dart';
import 'candidate_b/row_extents.dart';
import 'data.dart';
import 'grid_config.dart';

enum Candidate {
  a('A · TableView'),
  b('B · own viewport');

  const Candidate(this.label);
  final String label;

  static Candidate parse(String name) => name.toLowerCase() == 'a' ? a : b;
}

/// The extent candidate B gives content-sized rows before measuring them.
const double kContentEstimate = kRowHeight * 1.5;

/// Widgets-only app shell: no Material, no scrollbars, no overscroll glow,
/// so nothing animates on its own while frames are measured.
class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: const Color(0xFF4F46E5),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext context, Widget? _) => ScrollConfiguration(
        behavior: const SpikeScrollBehavior(),
        child: DefaultTextStyle(
          style: kCellStyle,
          child: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: SafeArea(child: child),
          ),
        ),
      ),
    );
  }
}

class SpikeScrollBehavior extends ScrollBehavior {
  const SpikeScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

/// Hosts one candidate grid and lets the benchmark or the viewer switch
/// candidate, row mode and row order.
class GridHarness extends StatefulWidget {
  const GridHarness({
    super.key,
    required this.candidate,
    required this.data,
    this.showOnStart = false,
    this.contentSized = false,
    this.cellMode = CellMode.text,
  });

  final Candidate candidate;
  final SpikeData data;
  final bool showOnStart;
  final bool contentSized;

  /// How candidate B builds data cells.
  final CellMode cellMode;

  @override
  GridHarnessState createState() => GridHarnessState();
}

class GridHarnessState extends State<GridHarness> {
  final ScrollController vertical = ScrollController();
  final ScrollController horizontal = ScrollController();
  late SpikeData _data = widget.data;
  late Candidate _candidate = widget.candidate;
  late bool _contentSized = widget.contentSized;
  late bool _visible = widget.showOnStart;
  late RowExtents _extents = _newExtents();
  int _generation = 0;

  Candidate get candidate => _candidate;
  bool get contentSized => _contentSized;
  RowExtents get extents => _extents;

  RowExtents _newExtents() => _contentSized
      ? MeasuredRowExtents(kRowCount, kContentEstimate)
      : FixedRowExtents(kRowCount, kRowHeight);

  /// Builds a fresh grid (new scroll positions, new row geometry).
  void show({required bool contentSized, Candidate? candidate}) {
    setState(() {
      _visible = true;
      _contentSized = contentSized;
      _candidate = candidate ?? _candidate;
      _extents = _newExtents();
      _generation++;
    });
  }

  /// Applies a new row order, as a sort or filter result would.
  void setOrder(Int32List order) {
    setState(() {
      _data = _data.withOrder(order);
      // Spike limit: B's measured extents belong to display positions.
      if (_extents.measuresContent) _extents = _newExtents();
    });
  }

  /// Scroll offset of the top of data row [row] (0-based, below the header).
  /// Candidate A in content-sized mode walks all rows before it; call this
  /// outside any timed section.
  double offsetOfRow(int row) {
    if (_candidate == Candidate.b) return _extents.offsetOf(row);
    if (!_contentSized) return row * kRowHeight;
    double offset = 0;
    for (int i = 0; i < row; i++) {
      offset += _data.estimatedHeightAt(i);
    }
    return offset;
  }

  @override
  void dispose() {
    vertical.dispose();
    horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.expand();
    final GridConfig config = GridConfig(
      data: _data,
      contentSized: _contentSized,
      vertical: vertical,
      horizontal: horizontal,
      cellMode: widget.cellMode,
    );
    return KeyedSubtree(
      key: ValueKey<int>(_generation),
      child: switch (_candidate) {
        Candidate.a => GridA(config: config),
        Candidate.b => GridB(config: config, extents: _extents),
      },
    );
  }
}
