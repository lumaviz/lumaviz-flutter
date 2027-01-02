import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

/// An order, as an app's own model might hold it.
class Order {
  Order(
    this.id,
    this.customer,
    this.city,
    this.status,
    this.placed,
    this.quantity,
    this.price, {
    this.note = '',
  });

  final int id;
  final String customer;
  final String city;
  final String status;
  final DateTime placed;
  int quantity;
  final double price;
  final String note;

  double get total => quantity * price;
}

const _customers = <String>[
  'Ada Silva', 'Chen Novak', 'Emeka Kim', 'Goran Mensah', 'Ines Garcia', //
  'Kofi Patel', 'Mateo Duarte', 'Omar Ahmed', 'Priya Weber', 'Hana Ito',
];
const _cities = <String>['Lima', 'Osaka', 'Berlin', 'Lagos', 'Quito'];

/// Each step an order goes through.
const statuses = <String>['New', 'Paid', 'Shipped', 'Returned'];

/// [count] made-up orders, the same ones every time.
List<Order> makeOrders([int count = 200]) => [
  for (int i = 0; i < count; i++)
    Order(
      1001 + i,
      _customers[(i * 7 + i ~/ 10) % 10],
      _cities[(i * 3 + i ~/ 7) % 5],
      statuses[(i * 5 + i ~/ 3) % 4],
      DateTime(2026, 1, 1 + (i * 37) % 365),
      1 + (i * 11) % 24,
      4.5 + (i * 173 % 900) / 10,
    ),
];

// --8<-- [start:columns]
/// The columns most samples show.
final orderColumns = <LvGridColumn<Order, Object?>>[
  LvGridColumn<Order, int>(
    id: 'id',
    label: 'Order',
    width: 76,
    value: (o) => o.id,
  ),
  LvGridColumn<Order, String>(
    id: 'customer',
    label: 'Customer',
    width: 140,
    value: (o) => o.customer,
  ),
  LvGridColumn<Order, String>(
    id: 'city',
    label: 'City',
    width: 96,
    value: (o) => o.city,
  ),
  LvGridColumn<Order, String>(
    id: 'status',
    label: 'Status',
    width: 100,
    value: (o) => o.status,
  ),
  LvGridColumn<Order, DateTime>(
    id: 'placed',
    label: 'Placed',
    width: 120,
    value: (o) => o.placed,
    formatter: const LvDateTimeFormatter('d MMM yyyy'),
  ),
  LvGridColumn<Order, int>(
    id: 'quantity',
    label: 'Qty',
    width: 72,
    value: (o) => o.quantity,
    alignment: AlignmentDirectional.centerEnd,
  ),
  LvGridColumn<Order, double>(
    id: 'total',
    label: 'Total',
    width: 110,
    value: (o) => o.total,
    formatter: const LvNumberFormatter(decimals: 2, prefix: r'$'),
    alignment: AlignmentDirectional.centerEnd,
  ),
];
// --8<-- [end:columns]
