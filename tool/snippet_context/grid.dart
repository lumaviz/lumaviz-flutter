// What the snippets about the grid take from the reader's app.
// ignore_for_file: depend_on_referenced_packages, public_member_api_docs
import 'package:flutter/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import 'app.dart';

late LvGridController controller;
late List<Order> orders;
late List<LvGridColumn<Order, Object?>> columns;

class StatusMenu extends SizedBox {
  const StatusMenu({
    required this.focusNode,
    required this.value,
    required this.onChanged,
    required this.onDismiss,
    super.key,
  });
  final FocusNode focusNode;
  final String? value;
  final ValueChanged<String> onChanged;
  final VoidCallback onDismiss;
}
