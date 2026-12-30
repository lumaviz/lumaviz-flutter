// A data grid from lumaviz_grid, on Flutter's widgets layer alone, over the
// app's own List<Order>:
//
// - a tap on a header sorts by its column; drag its edge to resize it, or
//   drag the header to move it;
// - the order number stays pinned at the start as the others scroll;
// - a search keeps the rows that contain every word typed;
// - "Group by status" puts the rows under a header for each status;
// - taps, Ctrl or ⌘ and Shift select rows, and the arrow keys move;
// - a double-click on a quantity edits it, from 1 to 999;
// - "Export CSV" writes the rows shown as CSV.
//
// Run it with `flutter run -d chrome`. Only the web platform is checked in:
// add another with `flutter create . --platforms macos` (or android, ios,
// windows, linux), and in the Lumaviz repository delete the
// test/widget_test.dart that adds.

import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

void main() => runApp(const GridExample());

/// One order: the app's own row type, read in place by the grid.
class Order {
  /// Creates an order.
  Order(
    this.id,
    this.customer,
    this.city,
    this.status,
    this.date,
    this.qty,
    this.price,
  );

  /// The order number.
  final int id;

  /// Who placed it.
  final String customer;

  /// Where it goes.
  final String city;

  /// How far it has got.
  final String status;

  /// When it was placed.
  final DateTime date;

  /// How many were ordered: edited in the grid, so not final.
  int qty;

  /// The price of one.
  final double price;

  /// [qty] times [price].
  double get total => qty * price;
}

/// 5,000 orders made up from their number.
final List<Order> orders = <Order>[
  for (int i = 0; i < 5000; i++)
    Order(
      i + 1,
      const <String>['Ada Silva', 'Bo Okafor', 'Chen Novak', 'Dara Kim'][i % 4],
      const <String>['Lima', 'Osaka', 'Lagos', 'Dublin', 'Quito'][i * 7 % 5],
      const <String>['New', 'Paid', 'Shipped', 'Delivered'][i * 3 % 4],
      DateTime.utc(2026).add(Duration(days: i * 37 % 365)),
      1 + i * 11 % 20,
      5 + (i * 7919 % 9500) / 100,
    ),
];

/// The example app, in a plain [WidgetsApp].
class GridExample extends StatelessWidget {
  /// Creates the app.
  const GridExample({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'lumaviz_grid',
    color: const Color(0xFF0072B2),
    textStyle: const TextStyle(fontSize: 14, color: Color(0xFF111827)),
    builder: (BuildContext context, Widget? child) => const ColoredBox(
      color: Color(0xFFFFFFFF),
      child: SafeArea(
        child: Padding(padding: EdgeInsets.all(16), child: OrdersGrid()),
      ),
    ),
  );
}

/// The orders, with a search box and buttons above them.
class OrdersGrid extends StatefulWidget {
  /// Creates the grid.
  const OrdersGrid({super.key});

  @override
  State<OrdersGrid> createState() => _OrdersGridState();
}

class _OrdersGridState extends State<OrdersGrid> {
  final LvGridController _controller = LvGridController();
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode(debugLabel: 'Search');
  String _status = '';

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

  Future<void> _export() async {
    // Write the chunks to a file as they come; here they are joined.
    final String csv = await _controller.csv().join();
    if (!mounted) return;
    setState(() => _status = 'CSV: ${csv.split('\r\n').length - 2} rows');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Container(
            width: 220,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF9CA3AF)),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Semantics(
              textField: true,
              label: 'Search',
              child: EditableText(
                controller: _search,
                focusNode: _searchFocus,
                style: const TextStyle(fontSize: 14, color: Color(0xFF111827)),
                cursorColor: const Color(0xFF0072B2),
                backgroundCursorColor: const Color(0xFF9CA3AF),
                maxLines: 1,
              ),
            ),
          ),
          _Button(
            label: _controller.groupedBy == null
                ? 'Group by status'
                : 'Ungroup',
            onPressed: () => setState(
              () => _controller.groupedBy == null
                  ? _controller.groupBy('status')
                  : _controller.clearGroup(),
            ),
          ),
          _Button(label: 'Export CSV', onPressed: _export),
          ValueListenableBuilder<int?>(
            valueListenable: _controller.shownRowCount,
            builder: (BuildContext context, int? shown, Widget? _) => Text(
              '${shown ?? orders.length} of ${orders.length} rows. $_status',
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Expanded(
        child: LvDataGrid<Order>(
          rows: orders,
          controller: _controller,
          pinnedColumns: 1,
          selection: const LvGridSelectionBehavior(
            mode: LvGridSelectionMode.multiple,
          ),
          columns: <LvGridColumn<Order, Object?>>[
            LvGridColumn<Order, int>(
              id: 'id',
              label: 'Order',
              width: 90,
              value: (Order o) => o.id,
            ),
            LvGridColumn<Order, String>(
              id: 'customer',
              label: 'Customer',
              width: 140,
              value: (Order o) => o.customer,
            ),
            LvGridColumn<Order, String>(
              id: 'city',
              label: 'City',
              value: (Order o) => o.city,
            ),
            LvGridColumn<Order, String>(
              id: 'status',
              label: 'Status',
              value: (Order o) => o.status,
            ),
            LvGridColumn<Order, DateTime>(
              id: 'date',
              label: 'Ordered',
              value: (Order o) => o.date,
              formatter: const LvDateTimeFormatter('d MMM yyyy'),
            ),
            LvGridColumn<Order, int>(
              id: 'qty',
              label: 'Qty',
              width: 80,
              value: (Order o) => o.qty,
              alignment: AlignmentDirectional.centerEnd,
              validate: (int qty) =>
                  qty < 1 || qty > 999 ? 'From 1 to 999' : null,
              // The app stores the value; the grid reads the row again.
              onCommit: (int row, int qty) => orders[row].qty = qty,
            ),
            LvGridColumn<Order, double>(
              id: 'total',
              label: 'Total',
              value: (Order o) => o.total,
              formatter: const LvNumberFormatter(decimals: 2),
              alignment: AlignmentDirectional.centerEnd,
            ),
          ],
        ),
      ),
    ],
  );
}

/// A text button on the widgets layer: it takes focus, and Enter or Space
/// press it, as a tap does.
class _Button extends StatelessWidget {
  const _Button({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: FocusableActionDetector(
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            onPressed();
            return null;
          },
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) {
            onPressed();
            return null;
          },
        ),
      },
      mouseCursor: SystemMouseCursors.click,
      child: Builder(
        builder: (BuildContext context) => GestureDetector(
          onTap: onPressed,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(
                color: Focus.of(context).hasFocus
                    ? const Color(0xFF0072B2)
                    : const Color(0xFF9CA3AF),
                width: Focus.of(context).hasFocus ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(label),
          ),
        ),
      ),
    ),
  );
}
