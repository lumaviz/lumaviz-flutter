import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';

import '../theme.dart';
import '../widgets.dart';
import 'code.dart';
import 'controls.dart';
import 'model.dart';

enum _Reference { none, average, target }

/// The sparkline's settings.
class SparklineModel extends PlaygroundModel {
  /// A sparkline with the default settings.
  SparklineModel() {
    reset();
  }

  @override
  String get title => 'Sparkline';

  @override
  String get slug => 'sparkline';

  @override
  String get summary =>
      'LvSparkline: a small chart for table cells, KPI tiles and inline text.';

  late LvSparklineKind _kind;
  late int _count;
  Color? _color;
  late double _lineWidth;
  late bool _first;
  late bool _last;
  late bool _high;
  late bool _low;
  late _Reference _reference;

  @override
  void reset() => update(() {
    _kind = LvSparklineKind.line;
    _count = 30;
    _color = null;
    _lineWidth = 2;
    _first = false;
    _last = true;
    _high = false;
    _low = false;
    _reference = _Reference.none;
  });

  @override
  Map<String, VoidCallback> get presets => <String, VoidCallback>{
    'Trend': () => update(() {
      reset();
      _high = true;
      _low = true;
    }),
    'Area': () => update(() {
      reset();
      _kind = LvSparklineKind.area;
      _reference = _Reference.average;
    }),
    'Bars': () => update(() {
      reset();
      _kind = LvSparklineKind.bar;
      _count = 14;
      _last = false;
      _reference = _Reference.target;
    }),
  };

  List<double> get _values {
    final math.Random random = math.Random(7);
    double y = 40;
    return <double>[
      for (int i = 0; i < _count; i++)
        y = (y + (random.nextDouble() - 0.45) * 8).clamp(5, 95),
    ];
  }

  LvSparklineMarkers? get _markers => _first || _last || _high || _low
      ? LvSparklineMarkers(first: _first, last: _last, high: _high, low: _low)
      : null;

  LvSparklineReferenceLine? get _referenceLine => switch (_reference) {
    _Reference.none => null,
    _Reference.average => const LvSparklineReferenceLine.average(),
    _Reference.target => const LvSparklineReferenceLine(50),
  };

  @override
  Widget buildPreview(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final List<double> values = _values;
    Widget sparkline(double width, double height) => SizedBox(
      width: width,
      height: height,
      child: LvSparkline.values(
        values,
        kind: _kind,
        color: _color,
        lineWidth: _lineWidth == 2 ? null : _lineWidth,
        markers: _markers,
        referenceLine: _referenceLine,
      ),
    );
    Widget row(String name, String value, double width) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 90,
            child: Text(name, style: TextStyle(color: colors.muted)),
          ),
          sparkline(width, 28),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.w600, color: colors.text),
          ),
        ],
      ),
    );
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          sparkline(320, 96),
          const SizedBox(height: 24),
          row('Revenue', '${values.last.toStringAsFixed(1)}k', 140),
          row('In a cell', '', 100),
        ],
      ),
    );
  }

  @override
  List<Widget> buildKnobs(BuildContext context) => <Widget>[
    KnobSection(
      title: 'Sparkline',
      children: <Widget>[
        ChoiceKnob<LvSparklineKind>(
          label: 'Kind',
          value: _kind,
          options: const <LvSparklineKind, String>{
            LvSparklineKind.line: 'Line',
            LvSparklineKind.area: 'Area',
            LvSparklineKind.bar: 'Bar',
          },
          onChanged: (LvSparklineKind v) => update(() => _kind = v),
        ),
        ChoiceKnob<int>(
          label: 'Values',
          value: _count,
          options: const <int, String>{14: '14', 30: '30', 90: '90'},
          onChanged: (int v) => update(() => _count = v),
        ),
        ColorKnob(
          label: 'Colour',
          value: _color,
          options: swatches,
          onChanged: (Color? v) => update(() => _color = v),
        ),
        if (_kind != LvSparklineKind.bar)
          SliderKnob(
            label: 'Line width',
            value: _lineWidth,
            min: _kind == LvSparklineKind.area ? 0 : 0.5,
            max: 4,
            step: 0.5,
            onChanged: (double v) => update(() => _lineWidth = v),
          ),
      ],
    ),
    KnobSection(
      title: 'Markers',
      children: <Widget>[
        ToggleKnob(
          label: 'First',
          value: _first,
          onChanged: (bool v) => update(() => _first = v),
        ),
        ToggleKnob(
          label: 'Last',
          value: _last,
          onChanged: (bool v) => update(() => _last = v),
        ),
        ToggleKnob(
          label: 'High',
          value: _high,
          onChanged: (bool v) => update(() => _high = v),
        ),
        ToggleKnob(
          label: 'Low',
          value: _low,
          onChanged: (bool v) => update(() => _low = v),
        ),
      ],
    ),
    KnobSection(
      title: 'Reference line',
      children: <Widget>[
        ChoiceKnob<_Reference>(
          label: 'Line at',
          value: _reference,
          options: const <_Reference, String>{
            _Reference.none: 'None',
            _Reference.average: 'Average',
            _Reference.target: 'Target (50)',
          },
          onChanged: (_Reference v) => update(() => _reference = v),
        ),
      ],
    ),
  ];

  @override
  String code() {
    final Code sparkline = Call(
      'LvSparkline.values',
      positional: const <Code>[Lit.variable('values')],
      named: <String, Code?>{
        'kind': _kind == LvSparklineKind.line
            ? null
            : Lit('LvSparklineKind.${_kind.name}'),
        'color': _color == null ? null : Lit('Color(${hexColor(_color!)})'),
        'lineWidth': _kind == LvSparklineKind.bar || _lineWidth == 2
            ? null
            : Lit.number(_lineWidth),
        'markers': _markers == null
            ? null
            : Call(
                'LvSparklineMarkers',
                named: <String, Code?>{
                  'first': _first ? const Lit('true') : null,
                  'last': _last ? const Lit('true') : null,
                  'high': _high ? const Lit('true') : null,
                  'low': _low ? const Lit('true') : null,
                },
              ),
        'referenceLine': switch (_reference) {
          _Reference.none => null,
          _Reference.average => const Call('LvSparklineReferenceLine.average'),
          _Reference.target => const Call(
            'LvSparklineReferenceLine',
            positional: <Code>[Lit('50')],
          ),
        },
      },
    );
    return '// values: a List<double>, read in place.\n'
        '${printCode(Call('SizedBox', named: <String, Code?>{'width': const Lit('120'), 'height': const Lit('28'), 'child': sparkline}))}';
  }
}
