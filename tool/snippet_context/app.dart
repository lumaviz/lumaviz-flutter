// What snippets on any page take from the reader's app.
// ignore_for_file: depend_on_referenced_packages, public_member_api_docs
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

class Sale {
  const Sale(this.day, this.total);
  final DateTime day;
  final double total;
}

class Order {
  Order(this.id, this.customer, this.date, this.total, this.status, this.qty);
  final String id;
  final String customer;
  final DateTime date;
  final double total;
  String status;
  int qty;
}

class Dashboard extends SizedBox {
  const Dashboard({super.key});
}

class Orders extends SizedBox {
  const Orders({super.key});
}

final List<Sale> sales = <Sale>[];
late Order order;
late Order updated;
late List<double> prices;
late String path;

late double speed;
late double charge;
late double level;
late double target;
late double setpoint;
late double progress;

const LvThemeData myDarkTokens = LvThemeData();
const LvThemeData brandTheme = LvThemeData();
const Widget child = SizedBox();
const Widget dashboard = child;
const Widget chart = child;
const Widget gauge = child;
const Widget grid = child;

void setState(VoidCallback change) => change();
