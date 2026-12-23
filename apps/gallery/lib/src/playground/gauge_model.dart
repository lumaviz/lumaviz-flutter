import 'package:flutter/widgets.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

import '../theme.dart';
import '../widgets.dart';
import 'code.dart';
import 'controls.dart';
import 'model.dart';

/// The value ranges the gauges offer.
const Map<String, (double, double)> _ranges = <String, (double, double)>{
  '0–100': (0, 100),
  '0–200': (0, 200),
  '10–30': (10, 30),
  '−50–50': (-50, 50),
};

const Map<int, String> _durations = <int, String>{
  0: 'None',
  250: '250 ms',
  500: '500 ms',
  1000: '1 s',
};

/// Settings both gauges share: the axis, the pointers' value, colour,
/// dragging and animation, and an annotation.
abstract class GaugeModel extends PlaygroundModel {
  late String _range;
  late double value;
  late int _tickCount;
  late int _minorTickCount;
  late LvGaugeTickPosition _tickPosition;
  late LvGaugeLabelPosition _labelPosition;
  late bool _showAxisLine;
  late bool _showTicks;
  late bool _showLabels;
  late double _lineWidth;
  late bool _bands;
  late bool marker;
  late bool bar;
  late LvGaugeMarkerShape _markerShape;
  late double _markerSize;
  late double _barThickness;
  late bool _roundBar;
  Color? _color;
  late bool _draggable;
  double? _step;
  late bool annotation;
  late int _duration;

  double get _min => _ranges[_range]!.$1;
  double get _max => _ranges[_range]!.$2;

  /// Sets the shared settings to their defaults.
  void resetShared() {
    _range = '0–100';
    value = 65;
    _tickCount = 10;
    _minorTickCount = 4;
    _tickPosition = LvGaugeTickPosition.inside;
    _labelPosition = LvGaugeLabelPosition.inside;
    _showAxisLine = true;
    _showTicks = true;
    _showLabels = true;
    _lineWidth = 6;
    _bands = false;
    marker = false;
    bar = false;
    _markerShape = LvGaugeMarkerShape.circle;
    _markerSize = 16;
    _barThickness = 6;
    _roundBar = false;
    _color = null;
    _draggable = true;
    _step = 1;
    annotation = true;
    _duration = 500;
  }

  /// Sets the value range by its label.
  void setRange(String range) {
    _range = range;
    value = value.clamp(_min, _max);
  }

  /// Hides the axis's ticks and labels, for rings and sliders.
  void plainAxis({double lineWidth = 6}) {
    _showTicks = false;
    _showLabels = false;
    _lineWidth = lineWidth;
  }

  /// Turns the three range bands on.
  void showBands() => _bands = true;

  /// Rounds the bar's ends.
  void roundBar() => _roundBar = true;

  List<LvRangeBand> get _bandList {
    if (!_bands) {
      return const <LvRangeBand>[];
    }
    final double span = _max - _min;
    return <LvRangeBand>[
      LvRangeBand(from: _min, to: _min + span * 0.6),
      LvRangeBand(from: _min + span * 0.6, to: _min + span * 0.8),
      LvRangeBand(from: _min + span * 0.8, to: _max),
    ];
  }

  /// The animation the gauge takes.
  Duration get duration => Duration(milliseconds: _duration);

  void _drag(double v) => update(() => value = v);

  /// The marker, as the settings make it.
  LvGaugeMarker markerPointer({double offset = 0}) => LvGaugeMarker(
    value: value,
    color: _color,
    shape: _markerShape,
    size: _markerSize,
    offset: offset,
    draggable: _draggable,
    step: _step,
    semanticLabel: 'Value',
    onChanged: _drag,
  );

  /// The bar, as the settings make it.
  LvGaugeBar barPointer({double offset = 0}) => LvGaugeBar(
    value: value,
    color: _color,
    thickness: _barThickness == _lineWidth ? null : _barThickness,
    strokeCap: _roundBar ? StrokeCap.round : StrokeCap.butt,
    offset: offset,
    draggable: _draggable,
    step: _step,
    semanticLabel: 'Value',
    onChanged: _drag,
  );

  /// Whether a needle is drawn; only the radial gauge has one.
  bool get hasNeedle => false;

  /// The value as the annotation shows it.
  Widget annotationText(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Text(
      value.round().toString(),
      style: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: colors.text,
      ),
    );
  }

  /// Controls for the axis, which [extra] adds to.
  Widget axisKnobs({List<Widget> extra = const <Widget>[]}) => KnobSection(
    title: 'Axis',
    children: <Widget>[
      ChoiceKnob<String>(
        label: 'Values',
        value: _range,
        options: <String, String>{for (final String r in _ranges.keys) r: r},
        onChanged: (String v) => update(() => setRange(v)),
      ),
      ...extra,
      SliderKnob(
        label: 'About this many ticks',
        value: _tickCount.toDouble(),
        min: 2,
        max: 20,
        step: 1,
        onChanged: (double v) => update(() => _tickCount = v.round()),
      ),
      SliderKnob(
        label: 'Minor ticks between',
        value: _minorTickCount.toDouble(),
        min: 0,
        max: 9,
        step: 1,
        onChanged: (double v) => update(() => _minorTickCount = v.round()),
      ),
      SliderKnob(
        label: 'Line width',
        value: _lineWidth,
        min: 1,
        max: 24,
        step: 1,
        onChanged: (double v) => update(() => _lineWidth = v),
      ),
      ChoiceKnob<LvGaugeTickPosition>(
        label: 'Ticks',
        value: _tickPosition,
        options: const <LvGaugeTickPosition, String>{
          LvGaugeTickPosition.inside: 'Inside',
          LvGaugeTickPosition.outside: 'Outside',
          LvGaugeTickPosition.cross: 'Across',
        },
        onChanged: (LvGaugeTickPosition v) => update(() => _tickPosition = v),
      ),
      ChoiceKnob<LvGaugeLabelPosition>(
        label: 'Labels',
        value: _labelPosition,
        options: const <LvGaugeLabelPosition, String>{
          LvGaugeLabelPosition.inside: 'Inside',
          LvGaugeLabelPosition.outside: 'Outside',
        },
        onChanged: (LvGaugeLabelPosition v) => update(() => _labelPosition = v),
      ),
      ToggleKnob(
        label: 'Axis line',
        value: _showAxisLine,
        onChanged: (bool v) => update(() => _showAxisLine = v),
      ),
      ToggleKnob(
        label: 'Ticks',
        value: _showTicks,
        onChanged: (bool v) => update(() => _showTicks = v),
      ),
      ToggleKnob(
        label: 'Labels',
        value: _showLabels,
        onChanged: (bool v) => update(() => _showLabels = v),
      ),
      ToggleKnob(
        label: 'Range bands',
        value: _bands,
        onChanged: (bool v) => update(() => _bands = v),
      ),
    ],
  );

  /// Controls for the pointers, which [needle] starts with.
  Widget pointerKnobs({List<Widget> needle = const <Widget>[]}) => KnobSection(
    title: 'Pointers',
    children: <Widget>[
      SliderKnob(
        label: 'Value',
        value: value,
        min: _min,
        max: _max,
        step: _step,
        onChanged: (double v) => update(() => value = v),
      ),
      ColorKnob(
        label: 'Colour',
        value: _color,
        options: swatches,
        onChanged: (Color? v) => update(() => _color = v),
      ),
      ...needle,
      ToggleKnob(
        label: 'Marker',
        value: marker,
        onChanged: (bool v) => update(() => marker = v),
      ),
      if (marker) ...<Widget>[
        ChoiceKnob<LvGaugeMarkerShape>(
          label: 'Marker shape',
          value: _markerShape,
          options: const <LvGaugeMarkerShape, String>{
            LvGaugeMarkerShape.circle: 'Circle',
            LvGaugeMarkerShape.square: 'Square',
            LvGaugeMarkerShape.diamond: 'Diamond',
            LvGaugeMarkerShape.triangle: 'Triangle',
          },
          onChanged: (LvGaugeMarkerShape v) => update(() => _markerShape = v),
        ),
        SliderKnob(
          label: 'Marker size',
          value: _markerSize,
          min: 6,
          max: 32,
          step: 1,
          onChanged: (double v) => update(() => _markerSize = v),
        ),
      ],
      ToggleKnob(
        label: 'Bar',
        value: bar,
        onChanged: (bool v) => update(() => bar = v),
      ),
      if (bar) ...<Widget>[
        SliderKnob(
          label: 'Bar thickness',
          value: _barThickness,
          min: 2,
          max: 24,
          step: 1,
          onChanged: (double v) => update(() => _barThickness = v),
        ),
        ToggleKnob(
          label: 'Round ends',
          value: _roundBar,
          onChanged: (bool v) => update(() => _roundBar = v),
        ),
      ],
    ],
  );

  /// Controls for dragging, the annotation and animation.
  Widget behaviourKnobs() => KnobSection(
    title: 'Behaviour',
    children: <Widget>[
      ToggleKnob(
        label: 'Drag to change',
        value: _draggable,
        onChanged: (bool v) => update(() => _draggable = v),
      ),
      if (_draggable)
        ChoiceKnob<double?>(
          label: 'Snap to',
          value: _step,
          options: <double?, String>{
            null: 'Any',
            1.0: '1',
            5.0: '5',
            10.0: '10',
          },
          onChanged: (double? v) => update(() => _step = v),
        ),
      ToggleKnob(
        label: 'Value annotation',
        value: annotation,
        onChanged: (bool v) => update(() => annotation = v),
      ),
      ChoiceKnob<int>(
        label: 'Animation',
        value: _duration,
        options: _durations,
        onChanged: (int v) => update(() => _duration = v),
      ),
    ],
  );

  /// The axis's named arguments that differ from their defaults, with
  /// [extra] first.
  Map<String, Code?> axisArgs([
    Map<String, Code?> extra = const <String, Code?>{},
  ]) => <String, Code?>{
    'min': _min == 0 ? null : Lit.number(_min),
    'max': _max == 100 ? null : Lit.number(_max),
    ...extra,
    'tickCount': _tickCount == 10 ? null : Lit('$_tickCount'),
    'minorTickCount': _minorTickCount == 4 ? null : Lit('$_minorTickCount'),
    'showAxisLine': _showAxisLine ? null : const Lit('false'),
    'showTicks': _showTicks ? null : const Lit('false'),
    'showLabels': _showLabels ? null : const Lit('false'),
    'tickPosition': _tickPosition == LvGaugeTickPosition.inside
        ? null
        : Lit('LvGaugeTickPosition.${_tickPosition.name}'),
    'labelPosition': _labelPosition == LvGaugeLabelPosition.inside
        ? null
        : Lit('LvGaugeLabelPosition.${_labelPosition.name}'),
    'lineWidth': _lineWidth == 6 ? null : Lit.number(_lineWidth),
    'ranges': _bands
        ? ListOf('LvRangeBand', <Code>[
            for (final LvRangeBand b in _bandList)
              Call(
                'LvRangeBand',
                named: <String, Code?>{
                  'from': Lit.number(b.from),
                  'to': Lit.number(b.to),
                },
              ),
          ])
        : null,
  };

  /// The arguments every pointer shares.
  Map<String, Code?> pointerArgs() => <String, Code?>{
    'value': const Lit.variable('value'),
    'color': _color == null ? null : Lit('Color(${hexColor(_color!)})'),
  };

  /// The dragging arguments, when the pointer drags.
  Map<String, Code?> dragArgs() => _draggable
      ? <String, Code?>{
          'draggable': const Lit('true'),
          'step': _step == null ? null : Lit.number(_step!),
          'semanticLabel': Lit.string('Value'),
          'onChanged': const Lit.variable(
            '(double v) => setState(() => value = v)',
          ),
        }
      : const <String, Code?>{};

  /// The marker's code, with [offset].
  Code markerCode({double offset = 0}) => Call(
    'LvGaugeMarker',
    named: <String, Code?>{
      ...pointerArgs(),
      'shape': _markerShape == LvGaugeMarkerShape.circle
          ? null
          : Lit('LvGaugeMarkerShape.${_markerShape.name}'),
      'size': _markerSize == 16 ? null : Lit.number(_markerSize),
      'offset': offset == 0 ? null : Lit.number(offset),
      ...dragArgs(),
    },
  );

  /// The bar's code, with [offset].
  Code barCode({double offset = 0}) => Call(
    'LvGaugeBar',
    named: <String, Code?>{
      ...pointerArgs(),
      'thickness': _barThickness == _lineWidth
          ? null
          : Lit.number(_barThickness),
      'offset': offset == 0 ? null : Lit.number(offset),
      'strokeCap': _roundBar ? const Lit('StrokeCap.round') : null,
      ...dragArgs(),
    },
  );

  /// The animation argument, when it isn't the default.
  Code? get durationCode => switch (_duration) {
    500 => null,
    0 => const Lit('Duration.zero'),
    _ => Call(
      'Duration',
      named: <String, Code?>{'milliseconds': Lit('$_duration')},
    ),
  };

  /// The comment above the code.
  String get header => _draggable
      ? '// value: a double in your State; onChanged sets it as you drag.\n'
      : '// value: a double; a new value animates the pointers to it.\n';

  /// The axis's [LvRangeBand]s.
  List<LvRangeBand> get bands => _bandList;

  /// The settings the axis takes, for the preview.
  ({
    double min,
    double max,
    int tickCount,
    int minorTickCount,
    bool showAxisLine,
    bool showTicks,
    bool showLabels,
    LvGaugeTickPosition tickPosition,
    LvGaugeLabelPosition labelPosition,
    double? lineWidth,
  })
  get axis => (
    min: _min,
    max: _max,
    tickCount: _tickCount,
    minorTickCount: _minorTickCount,
    showAxisLine: _showAxisLine,
    showTicks: _showTicks,
    showLabels: _showLabels,
    tickPosition: _tickPosition,
    labelPosition: _labelPosition,
    lineWidth: _lineWidth == 6 ? null : _lineWidth,
  );
}

/// The radial gauge's settings.
class RadialModel extends GaugeModel {
  /// A radial gauge with the default settings.
  RadialModel() {
    reset();
  }

  @override
  String get title => 'Radial gauge';

  @override
  String get slug => 'radial-gauge';

  @override
  String get summary =>
      'LvRadialGauge: arc axes, range bands, needles, markers, bars and '
      'annotations.';

  late double _startAngle;
  late double _sweepAngle;
  late bool _needle;
  late double _needleLength;
  late double _needleWidth;

  @override
  bool get hasNeedle => _needle;

  @override
  void reset() => update(() {
    resetShared();
    _startAngle = -135;
    _sweepAngle = 270;
    _needle = true;
    _needleLength = 0.75;
    _needleWidth = 4;
  });

  @override
  Map<String, VoidCallback> get presets => <String, VoidCallback>{
    'Speedometer': () => update(() {
      reset();
      setRange('0–200');
      value = 120;
      showBands();
    }),
    'Thermostat': () => update(() {
      reset();
      setRange('10–30');
      value = 21;
      _startAngle = -120;
      _sweepAngle = 240;
      _needle = false;
      bar = true;
      marker = true;
      roundBar();
    }),
    'Progress ring': () => update(() {
      reset();
      _startAngle = 0;
      _sweepAngle = 360;
      _needle = false;
      bar = true;
      roundBar();
      plainAxis(lineWidth: 14);
      _barThicknessTo(14);
    }),
    'Half dial': () => update(() {
      reset();
      _startAngle = -90;
      _sweepAngle = 180;
      _needle = false;
      marker = true;
      showBands();
    }),
  };

  void _barThicknessTo(double t) => _barThickness = t;

  @override
  Widget buildPreview(BuildContext context) {
    final a = axis;
    return LvRadialGauge(
      semanticLabel: 'Gauge',
      animationDuration: duration,
      axes: <LvArcAxis>[
        LvArcAxis(
          min: a.min,
          max: a.max,
          startAngle: _startAngle,
          sweepAngle: _sweepAngle,
          tickCount: a.tickCount,
          minorTickCount: a.minorTickCount,
          showAxisLine: a.showAxisLine,
          showTicks: a.showTicks,
          showLabels: a.showLabels,
          tickPosition: a.tickPosition,
          labelPosition: a.labelPosition,
          lineWidth: a.lineWidth,
          ranges: bands,
        ),
      ],
      pointers: <LvPointer>[
        if (bar) barPointer(),
        if (_needle)
          LvGaugeNeedle(
            value: value,
            color: _color,
            length: _needleLength,
            width: _needleWidth,
            draggable: _draggable,
            step: _step,
            semanticLabel: 'Value',
            onChanged: _drag,
          ),
        if (marker) markerPointer(),
      ],
      annotations: <LvRadialAnnotation>[
        if (annotation)
          LvRadialAnnotation(
            angle: _needle ? 180 : 0,
            radius: _needle ? 0.45 : 0,
            child: annotationText(context),
          ),
      ],
    );
  }

  @override
  List<Widget> buildKnobs(BuildContext context) => <Widget>[
    axisKnobs(
      extra: <Widget>[
        SliderKnob(
          label: 'Start angle',
          value: _startAngle,
          min: -180,
          max: 180,
          step: 5,
          format: (double v) => '${v.round()}°',
          onChanged: (double v) => update(() => _startAngle = v),
        ),
        SliderKnob(
          label: 'Sweep',
          value: _sweepAngle,
          min: 30,
          max: 360,
          step: 5,
          format: (double v) => '${v.round()}°',
          onChanged: (double v) => update(() => _sweepAngle = v),
        ),
      ],
    ),
    pointerKnobs(
      needle: <Widget>[
        ToggleKnob(
          label: 'Needle',
          value: _needle,
          onChanged: (bool v) => update(() => _needle = v),
        ),
        if (_needle) ...<Widget>[
          SliderKnob(
            label: 'Needle length',
            value: _needleLength,
            min: 0.3,
            max: 1,
            step: 0.05,
            onChanged: (double v) => update(() => _needleLength = v),
          ),
          SliderKnob(
            label: 'Needle width',
            value: _needleWidth,
            min: 1,
            max: 12,
            step: 1,
            onChanged: (double v) => update(() => _needleWidth = v),
          ),
        ],
      ],
    ),
    behaviourKnobs(),
  ];

  @override
  String code() {
    final Map<String, Code?> axisNamed = axisArgs(<String, Code?>{
      'startAngle': _startAngle == -135 ? null : Lit.number(_startAngle),
      'sweepAngle': _sweepAngle == 270 ? null : Lit.number(_sweepAngle),
    });
    final bool defaultAxis = axisNamed.values.every((Code? c) => c == null);
    final Code gauge = Call(
      'LvRadialGauge',
      named: <String, Code?>{
        'semanticLabel': Lit.string('Gauge'),
        'axes': defaultAxis
            ? null
            : ListOf('LvArcAxis', <Code>[Call('LvArcAxis', named: axisNamed)]),
        'pointers': ListOf('LvPointer', <Code>[
          if (bar) barCode(),
          if (_needle)
            Call(
              'LvGaugeNeedle',
              named: <String, Code?>{
                ...pointerArgs(),
                'length': _needleLength == 0.75
                    ? null
                    : Lit.number(_needleLength),
                'width': _needleWidth == 4 ? null : Lit.number(_needleWidth),
                ...dragArgs(),
              },
            ),
          if (marker) markerCode(),
        ]),
        'annotations': annotation
            ? ListOf('LvRadialAnnotation', <Code>[
                Call(
                  'LvRadialAnnotation',
                  named: <String, Code?>{
                    'angle': _needle ? const Lit('180') : null,
                    'radius': _needle ? const Lit('0.45') : null,
                    'child': const Lit.variable(r"Text('${value.round()}')"),
                  },
                ),
              ])
            : null,
        'animationDuration': durationCode,
      },
    );
    return '$header${printCode(gauge)}';
  }
}

/// The linear gauge's settings.
class LinearModel extends GaugeModel {
  /// A linear gauge with the default settings.
  LinearModel() {
    reset();
  }

  @override
  String get title => 'Linear gauge';

  @override
  String get slug => 'linear-gauge';

  @override
  String get summary =>
      'LvLinearGauge: horizontal or vertical axes, bands, bars, markers and '
      'annotations.';

  late Axis _orientation;
  late bool _inverted;

  @override
  void reset() => update(() {
    resetShared();
    _orientation = Axis.horizontal;
    _inverted = false;
    bar = true;
    marker = true;
    annotation = false;
    _markerShapeTo(LvGaugeMarkerShape.triangle);
  });

  void _markerShapeTo(LvGaugeMarkerShape shape) => _markerShape = shape;

  @override
  Map<String, VoidCallback> get presets => <String, VoidCallback>{
    'Fuel': () => update(() {
      reset();
      showBands();
      annotation = true;
    }),
    'Thermometer': () => update(() {
      reset();
      _orientation = Axis.vertical;
      setRange('−50–50');
      value = 21;
      marker = false;
      roundBar();
    }),
    'Volume slider': () => update(() {
      reset();
      plainAxis(lineWidth: 4);
      _markerShapeTo(LvGaugeMarkerShape.circle);
    }),
  };

  // The marker sits outside the line and the annotation beyond it, clear of
  // the labels inside.
  static const double _markerOffset = -14;
  static const double _annotationOffset = -34;

  @override
  Widget buildPreview(BuildContext context) {
    final a = axis;
    final Widget gauge = LvLinearGauge(
      semanticLabel: 'Gauge',
      orientation: _orientation,
      animationDuration: duration,
      axes: <LvLinearAxis>[
        LvLinearAxis(
          min: a.min,
          max: a.max,
          inverted: _inverted,
          tickCount: a.tickCount,
          minorTickCount: a.minorTickCount,
          showAxisLine: a.showAxisLine,
          showTicks: a.showTicks,
          showLabels: a.showLabels,
          tickPosition: a.tickPosition,
          labelPosition: a.labelPosition,
          lineWidth: a.lineWidth,
          ranges: bands,
        ),
      ],
      pointers: <LvPointer>[
        if (bar) barPointer(),
        if (marker) markerPointer(offset: _markerOffset),
      ],
      annotations: <LvLinearAnnotation>[
        if (annotation)
          LvLinearAnnotation(
            value: value,
            offset: _annotationOffset,
            child: annotationText(context),
          ),
      ],
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: _orientation == Axis.horizontal
            ? gauge
            : SizedBox(height: 320, child: gauge),
      ),
    );
  }

  @override
  List<Widget> buildKnobs(BuildContext context) => <Widget>[
    axisKnobs(
      extra: <Widget>[
        ChoiceKnob<Axis>(
          label: 'Orientation',
          value: _orientation,
          options: const <Axis, String>{
            Axis.horizontal: 'Horizontal',
            Axis.vertical: 'Vertical',
          },
          onChanged: (Axis v) => update(() => _orientation = v),
        ),
        ToggleKnob(
          label: 'Inverted',
          value: _inverted,
          onChanged: (bool v) => update(() => _inverted = v),
        ),
      ],
    ),
    pointerKnobs(),
    behaviourKnobs(),
  ];

  @override
  String code() {
    final Map<String, Code?> axisNamed = axisArgs(<String, Code?>{
      'inverted': _inverted ? const Lit('true') : null,
    });
    final bool defaultAxis = axisNamed.values.every((Code? c) => c == null);
    final Code gauge = Call(
      'LvLinearGauge',
      named: <String, Code?>{
        'semanticLabel': Lit.string('Gauge'),
        'orientation': _orientation == Axis.vertical
            ? const Lit('Axis.vertical')
            : null,
        'axes': defaultAxis
            ? null
            : ListOf('LvLinearAxis', <Code>[
                Call('LvLinearAxis', named: axisNamed),
              ]),
        'pointers': ListOf('LvPointer', <Code>[
          if (bar) barCode(),
          if (marker) markerCode(offset: _markerOffset),
        ]),
        'annotations': annotation
            ? ListOf('LvLinearAnnotation', <Code>[
                Call(
                  'LvLinearAnnotation',
                  named: <String, Code?>{
                    'value': const Lit.variable('value'),
                    'offset': Lit.number(_annotationOffset),
                    'child': const Lit.variable(r"Text('${value.round()}')"),
                  },
                ),
              ])
            : null,
        'animationDuration': durationCode,
      },
    );
    return '$header${printCode(gauge)}';
  }
}
