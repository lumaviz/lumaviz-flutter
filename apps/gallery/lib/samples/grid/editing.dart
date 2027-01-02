import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class Task {
  Task(this.title, this.hours, this.done);

  String title;
  double hours;
  bool done;
}

/// Writes true and false as words.
class YesNo implements LvFormatter<bool> {
  const YesNo();

  @override
  String format(bool value) => value ? 'Yes' : 'Not yet';
}

class GridEditingSample extends StatefulWidget {
  const GridEditingSample({super.key});

  @override
  State<GridEditingSample> createState() => _GridEditingSampleState();
}

class _GridEditingSampleState extends State<GridEditingSample> {
  final _tasks = [
    Task('Write the release notes', 2, true),
    Task('Record the demo', 3.5, false),
    Task('Reply to the survey', 0.5, true),
    Task('Plan the next sprint', 1.5, false),
    Task('Fix the flaky test', 4, false),
    Task('Update the onboarding guide', 2.5, false),
  ];

  // --8<-- [start:columns]
  // onCommit makes a column editable. Store the value, and the grid reads
  // the row again. The value's type picks the editor.
  late final _columns = <LvGridColumn<Task, Object?>>[
    LvGridColumn<Task, String>(
      id: 'title',
      label: 'Task',
      width: 280,
      value: (t) => t.title,
      validate: (text) => text.trim().isEmpty ? 'Give it a name' : null,
      onCommit: (row, text) => _tasks[row].title = text,
    ),
    LvGridColumn<Task, double>(
      id: 'hours',
      label: 'Hours',
      value: (t) => t.hours,
      formatter: const LvNumberFormatter(decimals: 1),
      alignment: AlignmentDirectional.centerEnd,
      validate: (hours) => hours <= 0 || hours > 40 ? 'Between 0 and 40' : null,
      onCommit: (row, hours) => _tasks[row].hours = hours,
    ),
    LvGridColumn<Task, bool>(
      id: 'done',
      label: 'Done',
      value: (t) => t.done,
      formatter: const YesNo(),
      onCommit: (row, done) => _tasks[row].done = done,
    ),
  ];
  // --8<-- [end:columns]

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Double-tap a cell, or select it and press Enter.'),
      const SizedBox(height: 12),
      Expanded(
        child: LvDataGrid<Task>(rows: _tasks, columns: _columns),
      ),
    ],
  );
}
