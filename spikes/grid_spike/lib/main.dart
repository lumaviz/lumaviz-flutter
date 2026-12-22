// An interactive viewer for eyeballing both candidates:
//
//   flutter run --profile -d <device>

import 'package:flutter/widgets.dart';

import 'data.dart';
import 'harness.dart';

void main() {
  runApp(SpikeApp(child: _Viewer(data: SpikeData.create())));
}

class _Viewer extends StatefulWidget {
  const _Viewer({required this.data});

  final SpikeData data;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  final GlobalKey<GridHarnessState> _grid = GlobalKey<GridHarnessState>();
  Candidate _candidate = Candidate.parse(
    const String.fromEnvironment('CANDIDATE', defaultValue: 'b'),
  );
  bool _contentSized = false;
  bool _reversed = false;

  GridHarnessState get _state => _grid.currentState!;

  void _show({Candidate? candidate, bool? contentSized}) {
    setState(() {
      _candidate = candidate ?? _candidate;
      _contentSized = contentSized ?? _contentSized;
      _reversed = false;
    });
    _state.show(contentSized: _contentSized, candidate: _candidate);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final Candidate c in Candidate.values)
                _Button(
                  c.label,
                  selected: c == _candidate,
                  onTap: () => _show(candidate: c),
                ),
              _Button(
                'Fixed rows',
                selected: !_contentSized,
                onTap: () => _show(contentSized: false),
              ),
              _Button(
                'Content-sized rows',
                selected: _contentSized,
                onTap: () => _show(contentSized: true),
              ),
              _Button(
                'Reverse order',
                selected: _reversed,
                onTap: () {
                  setState(() => _reversed = !_reversed);
                  _state.setOrder(
                    _reversed ? reversedOrder() : identityOrder(),
                  );
                },
              ),
              _Button(
                'Jump to row 900,000',
                onTap: () => _state.vertical.jumpTo(_state.offsetOfRow(900000)),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridHarness(
            key: _grid,
            candidate: _candidate,
            data: widget.data,
            showOnStart: true,
            contentSized: _contentSized,
          ),
        ),
      ],
    );
  }
}

class _Button extends StatelessWidget {
  const _Button(this.label, {required this.onTap, this.selected = false});

  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF4F46E5) : const Color(0xFFE4E8F2),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: selected
                  ? const Color(0xFFFFFFFF)
                  : const Color(0xFF111827),
            ),
          ),
        ),
      ),
    );
  }
}
