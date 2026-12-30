import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import '../theme.dart';
import '../widgets.dart';

/// Orders made up from their row number. Numbers and codes live in typed
/// lists, and names and cities are picked by index, so a million orders
/// take 16 MB and no object per row, as an app's own columns or a
/// database cursor would.
class OrderData {
  /// [length] orders, the same ones every time.
  OrderData(this.length)
    : quantities = Int32List(length),
      prices = Float64List(length),
      cities = Uint8List(length),
      statuses = Uint8List(length),
      days = Int16List(length) {
    int seed = 0x2545F491;
    int next() {
      // xorshift32: fast, and the same on the VM and the web.
      seed ^= (seed << 13) & 0xFFFFFFFF;
      seed ^= seed >> 17;
      seed ^= (seed << 5) & 0xFFFFFFFF;
      return seed;
    }

    for (int i = 0; i < length; i++) {
      quantities[i] = 1 + next() % 24;
      prices[i] = 2 + (next() % 49800) / 100;
      cities[i] = next() % cityNames.length;
      statuses[i] = next() % statusNames.length;
      days[i] = next() % 365;
    }
  }

  final int length;
  final Int32List quantities;
  final Float64List prices;
  final Uint8List cities;
  final Uint8List statuses;

  /// Days since 1 January 2026.
  final Int16List days;

  static const List<String> cityNames = <String>[
    'Amsterdam',
    'Berlin',
    'Cairo',
    'Dublin',
    'Helsinki',
    'Lagos',
    'Lima',
    'Mumbai',
    'Osaka',
    'Quito',
    'Seoul',
    'Toronto',
  ];

  static const List<String> statusNames = <String>[
    'New',
    'Paid',
    'Packed',
    'Shipped',
    'Delivered',
    'Returned',
  ];

  static const List<String> _first = <String>[
    'Ada',
    'Bo',
    'Chen',
    'Dara',
    'Emeka',
    'Farah',
    'Goran',
    'Hana',
    'Ines',
    'Jun',
    'Kofi',
    'Lena',
    'Mateo',
    'Nia',
    'Omar',
    'Priya',
  ];

  static const List<String> _last = <String>[
    'Silva',
    'Okafor',
    'Novak',
    'Haddad',
    'Kim',
    'Larsen',
    'Mensah',
    'Ito',
    'Garcia',
    'Rossi',
    'Patel',
    'Weber',
    'Duarte',
    'Moreau',
    'Ahmed',
    'Quinn',
  ];

  static final DateTime _start = DateTime.utc(2026);

  String customerOf(int row) =>
      '${_first[(row * 7 + row ~/ 97) % 16]} ${_last[(row * 13 + row ~/ 16) % 16]}';

  double totalOf(int row) => quantities[row] * prices[row];

  /// The value of [column] at [row], for [LvDataGrid.indexed].
  Object? cellValue(int row, int column) => switch (column) {
    0 => row + 1,
    1 => customerOf(row),
    2 => cityNames[cities[row]],
    3 => statusNames[statuses[row]],
    4 => _start.add(Duration(days: days[row])),
    5 => quantities[row],
    6 => prices[row],
    _ => totalOf(row),
  };

  /// The grid's columns, in the order [cellValue] reads them. Quantities
  /// are editable: a commit stores the value in [quantities], and the grid
  /// reads the row again, so the total follows.
  List<LvGridColumn<int, Object?>> columns() => <LvGridColumn<int, Object?>>[
    const LvGridColumn<int, int>(id: 'id', label: 'Order', width: 96),
    const LvGridColumn<int, String>(
      id: 'customer',
      label: 'Customer',
      width: 160,
    ),
    const LvGridColumn<int, String>(id: 'city', label: 'City', width: 120),
    const LvGridColumn<int, String>(id: 'status', label: 'Status', width: 110),
    const LvGridColumn<int, DateTime>(
      id: 'date',
      label: 'Ordered',
      width: 120,
      // ISO dates read the same way round in a right-to-left layout,
      // where the bidi algorithm would show "9 Dec 2026" as "Dec 2026 9".
      formatter: LvDateTimeFormatter('yyyy-MM-dd'),
    ),
    LvGridColumn<int, int>(
      id: 'quantity',
      label: 'Qty',
      width: 80,
      alignment: AlignmentDirectional.centerEnd,
      validate: (int value) =>
          value < 1 || value > 999 ? 'From 1 to 999' : null,
      onCommit: (int row, int value) => quantities[row] = value,
    ),
    const LvGridColumn<int, double>(
      id: 'price',
      label: 'Unit price',
      width: 110,
      alignment: AlignmentDirectional.centerEnd,
      formatter: LvNumberFormatter(decimals: 2),
    ),
    const LvGridColumn<int, double>(
      id: 'total',
      label: 'Total',
      width: 120,
      alignment: AlignmentDirectional.centerEnd,
      formatter: LvNumberFormatter(decimals: 2),
    ),
  ];

  /// Headers over the buyer's, the progress's and the amount's columns.
  static const List<LvGridHeaderGroup> headerGroups = <LvGridHeaderGroup>[
    LvGridHeaderGroup(label: 'Buyer', columns: <String>['customer', 'city']),
    LvGridHeaderGroup(label: 'Progress', columns: <String>['status', 'date']),
    LvGridHeaderGroup(
      label: 'Amount',
      columns: <String>['quantity', 'price', 'total'],
    ),
  ];
}

/// A data grid over 10,000 to 1,000,000 orders: sort, search, group,
/// select, edit, pages, right to left and CSV export.
class GridDemo extends StatefulWidget {
  const GridDemo({super.key});

  @override
  State<GridDemo> createState() => _GridDemoState();
}

class _GridDemoState extends State<GridDemo> {
  static const List<int> _sizes = <int>[10000, 100000, 1000000];
  static const String _hint =
      'Tap a header to sort, drag its edge to resize, drag it to move. '
      'Double-click a quantity to edit it. Arrow keys move, Space selects.';
  static const String _webNote =
      'In a browser, a text sort over 1M rows pauses the page for a moment: '
      'the web gives Flutter no background isolate, and native apps sort '
      'off the UI thread.';

  final LvGridController _controller = LvGridController();
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode(debugLabel: 'Search');
  OrderData _data = OrderData(100000);
  late List<LvGridColumn<int, Object?>> _columns = _data.columns();
  bool _rtl = false;
  String? _exported;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => _controller.search = _search.text);
  }

  @override
  void dispose() {
    _controller.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _setSize(int rows) {
    if (rows == _data.length) return;
    setState(() {
      _data = OrderData(rows);
      _columns = _data.columns();
      _controller
        ..clearSelection()
        ..reset();
      _exported = null;
    });
  }

  Future<void> _export() async {
    final Stopwatch watch = Stopwatch()..start();
    final String csv = await _controller.csv().join();
    if (!mounted) return;
    setState(
      () => _exported =
          'CSV: ${_count(csv.length)} characters in '
          '${watch.elapsedMilliseconds} ms',
    );
  }

  static String _count(int n) {
    final String digits = '$n';
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final bool grouped = _controller.groupedBy != null;
    final bool paged = _controller.pageSize != null;
    final Widget grid = LvDataGrid<int>.indexed(
      rowCount: _data.length,
      columns: _columns,
      cellValue: _data.cellValue,
      controller: _controller,
      pinnedColumns: 1,
      headerGroups: OrderData.headerGroups,
      selection: const LvGridSelectionBehavior(
        mode: LvGridSelectionMode.multiple,
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: DemoPanel(
        title: '${_count(_data.length)} orders',
        caption: kIsWeb ? '$_hint $_webNote' : _hint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                for (final int rows in _sizes)
                  GalleryButton(
                    label: rows == 1000000
                        ? '1M rows'
                        : '${rows ~/ 1000}K rows',
                    selected: _data.length == rows,
                    onPressed: () => _setSize(rows),
                  ),
                GalleryButton(
                  label: 'Group by status',
                  selected: grouped,
                  onPressed: () => setState(
                    () => grouped
                        ? _controller.clearGroup()
                        : _controller.groupBy('status'),
                  ),
                ),
                GalleryButton(
                  label: 'Pages of 100',
                  selected: paged,
                  onPressed: () =>
                      setState(() => _controller.pageSize = paged ? null : 100),
                ),
                GalleryButton(
                  label: 'Right to left',
                  selected: _rtl,
                  onPressed: () => setState(() => _rtl = !_rtl),
                ),
                GalleryButton(label: 'Export CSV', onPressed: _export),
                SizedBox(
                  width: 200,
                  child: _SearchBox(
                    controller: _search,
                    focusNode: _searchFocus,
                    colors: colors,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<int?>(
              valueListenable: _controller.shownRowCount,
              builder: (BuildContext context, int? shown, Widget? _) => Text(
                <String>[
                  if (shown != null) '${_count(shown)} rows shown',
                  ?_exported,
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Directionality(
                textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: grid),
                    if (paged) LvGridPager(controller: _controller),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A one-line text field on the widgets layer, for the grid's search.
class _SearchBox extends StatelessWidget {
  const _SearchBox({
    required this.controller,
    required this.focusNode,
    required this.colors,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final GalleryColors colors;

  @override
  Widget build(BuildContext context) => Semantics(
    textField: true,
    label: 'Search',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Stack(
        children: <Widget>[
          ListenableBuilder(
            listenable: controller,
            builder: (BuildContext context, Widget? _) =>
                controller.text.isEmpty
                ? Text(
                    'Search, e.g. lima paid',
                    style: TextStyle(fontSize: 13, color: colors.muted),
                  )
                : const SizedBox.shrink(),
          ),
          EditableText(
            controller: controller,
            focusNode: focusNode,
            style: TextStyle(fontSize: 13, color: colors.text),
            cursorColor: colors.accent,
            backgroundCursorColor: colors.muted,
            selectionColor: colors.selection,
            maxLines: 1,
          ),
        ],
      ),
    ),
  );
}
