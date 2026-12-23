import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import '../data.dart';
import 'code.dart';
import 'controls.dart';
import 'model.dart';

/// The series types the playground draws.
enum SeriesKind {
  /// [LvLineSeries].
  line('Line', 'LvLineSeries'),

  /// [LvStepLineSeries].
  step('Step', 'LvStepLineSeries'),

  /// [LvAreaSeries].
  area('Area', 'LvAreaSeries'),

  /// [LvBarSeries].
  bar('Bar', 'LvBarSeries'),

  /// [LvScatterSeries].
  scatter('Scatter', 'LvScatterSeries');

  const SeriesKind(this.label, this.type);

  /// The button's label.
  final String label;

  /// The class name.
  final String type;
}

/// Palettes for the theme section; the first is the theme's own.
const Map<String, List<Color>?> palettes = <String, List<Color>?>{
  'Theme': null,
  'Ocean': <Color>[Color(0xFF0369A1), Color(0xFF0D9488), Color(0xFF6366F1)],
  'Sunset': <Color>[Color(0xFFC2410C), Color(0xFFB45309), Color(0xFFBE185D)],
  'Forest': <Color>[Color(0xFF15803D), Color(0xFF4D7C0F), Color(0xFF0F766E)],
};

const Map<int, String> _pointCounts = <int, String>{
  50: '50',
  1000: '1k',
  100000: '100k',
  1000000: '1M',
};

// How the point counts read in labels.
const Map<int, String> _spoken = <int, String>{
  50: '50',
  1000: '1,000',
  100000: '100,000',
  1000000: '1,000,000',
};

/// The Cartesian chart's settings.
class ChartModel extends PlaygroundModel {
  /// A chart with the default settings.
  ChartModel() {
    reset();
  }

  @override
  String get title => 'Chart';

  @override
  String get slug => 'chart';

  @override
  String get summary =>
      'LvCartesianChart: series, axes, zoom, pan, trackball, tooltip, legend '
      'and theme.';

  late SeriesKind _kind;
  late int _seriesCount;
  late int _points;
  Color? _color;
  late double _width;
  late LvStepMode _stepMode;
  late LvDownsampling _downsampling;
  late double _widthFactor;
  late LvMarkerShape _shape;
  late double _markerSize;
  late bool _logY;
  late bool _yFromZero;
  late bool _fitY;
  late int _xTicks;
  late int _yTicks;
  late bool _xGrid;
  late bool _yGrid;
  late bool _xLabels;
  late bool _yLabels;
  late bool _xLine;
  late bool _yLine;
  LvAxes? _zoom;
  late bool _mouseWheel;
  LvAxes? _pan;
  late bool _trackball;
  late bool _trackballLine;
  late bool _trackballMarkers;
  late bool _tooltip;
  LvLegendPosition? _legend;
  late bool _legendToggles;
  late String _palette;

  @override
  void reset() => update(() {
    _kind = SeriesKind.line;
    _seriesCount = 2;
    _points = 1000;
    _color = null;
    _width = 2;
    _stepMode = LvStepMode.after;
    _downsampling = LvDownsampling.minMax;
    _widthFactor = 0.7;
    _shape = LvMarkerShape.circle;
    _markerSize = 6;
    _logY = false;
    _yFromZero = false;
    _fitY = false;
    _xTicks = 5;
    _yTicks = 5;
    _xGrid = true;
    _yGrid = true;
    _xLabels = true;
    _yLabels = true;
    _xLine = true;
    _yLine = true;
    _zoom = LvAxes.x;
    _mouseWheel = true;
    _pan = LvAxes.x;
    _trackball = true;
    _trackballLine = true;
    _trackballMarkers = true;
    _tooltip = false;
    _legend = LvLegendPosition.bottom;
    _legendToggles = true;
    _palette = 'Theme';
  });

  @override
  Map<String, VoidCallback> get presets => <String, VoidCallback>{
    'Million points': () => update(() {
      reset();
      _seriesCount = 1;
      _points = 1000000;
      _legend = null;
    }),
    'Bars': () => update(() {
      reset();
      _kind = SeriesKind.bar;
      _seriesCount = 1;
      _points = 50;
      _yFromZero = true;
      _trackball = false;
      _tooltip = true;
      _xGrid = false;
      _legend = null;
    }),
    'Scatter': () => update(() {
      reset();
      _kind = SeriesKind.scatter;
      _points = 1000;
      _zoom = LvAxes.both;
      _pan = LvAxes.both;
      _trackball = false;
      _tooltip = true;
    }),
    'Log scale': () => update(() {
      reset();
      _logY = true;
      _kind = SeriesKind.area;
      _seriesCount = 1;
      _legend = null;
    }),
  };

  // Data, kept while the settings that shape it stay the same.
  List<LvXYColumns>? _data;
  Object? _dataKey;

  List<LvXYColumns> get _series {
    final Object key = Object.hash(
      _kind == SeriesKind.scatter,
      _seriesCount,
      _points,
      _logY,
    );
    if (_data == null || _dataKey != key) {
      _dataKey = key;
      _data = <LvXYColumns>[
        for (int i = 0; i < _seriesCount; i++)
          _kind == SeriesKind.scatter
              ? _cloud(_points, i)
              : _walk(_points, i, positive: _logY),
      ];
    }
    return _data!;
  }

  static LvXYColumns _walk(int count, int i, {required bool positive}) {
    final LvXYColumns walk = randomWalk(
      count,
      seed: i + 1,
      start: 40 + i * 25,
      step: count <= 50 ? 12 : 2,
    );
    if (!positive) {
      return walk;
    }
    final Float64List ys = Float64List(count);
    for (int j = 0; j < count; j++) {
      ys[j] = math.pow(10, 1 + (walk.y[j] - 40) / 60).toDouble();
    }
    return LvXYColumns(x: walk.x, y: ys);
  }

  static LvXYColumns _cloud(int count, int i) {
    final math.Random random = math.Random(11 + i);
    final Float64List xs = Float64List(count);
    final Float64List ys = Float64List(count);
    double gauss() =>
        math.sqrt(-2 * math.log(1 - random.nextDouble())) *
        math.cos(2 * math.pi * random.nextDouble());
    for (int j = 0; j < count; j++) {
      xs[j] = 30 + i * 22 + gauss() * 10;
      ys[j] = 40 + i * 15 + gauss() * 9;
    }
    return LvXYColumns(x: xs, y: ys, sortedByX: false);
  }

  bool get _hasWidth =>
      _kind == SeriesKind.line ||
      _kind == SeriesKind.step ||
      _kind == SeriesKind.area;

  LvCartesianSeries _seriesAt(int i, LvXYData data) {
    final String name = 'Series ${i + 1}';
    final Color? color = i == 0 ? _color : null;
    final double? width = _width == 2 ? null : _width;
    return switch (_kind) {
      SeriesKind.line => LvLineSeries(
        data: data,
        name: name,
        color: color,
        width: width,
        downsampling: _downsampling,
      ),
      SeriesKind.step => LvStepLineSeries(
        data: data,
        name: name,
        color: color,
        width: width,
        mode: _stepMode,
      ),
      SeriesKind.area => LvAreaSeries(
        data: data,
        name: name,
        color: color,
        lineWidth: width,
        downsampling: _downsampling,
      ),
      SeriesKind.bar => LvBarSeries(
        data: data,
        name: name,
        color: color,
        widthFactor: _widthFactor,
      ),
      SeriesKind.scatter => LvScatterSeries(
        data: data,
        name: name,
        color: color,
        size: _markerSize,
        shape: _shape,
      ),
    };
  }

  String get _label =>
      '${_seriesCount == 1 ? 'One series' : '$_seriesCount series'} of '
      '${_spoken[_points]} points';

  @override
  Widget buildPreview(BuildContext context) {
    final List<LvXYColumns> data = _series;
    final Widget chart = LvCartesianChart(
      semanticLabel: _label,
      xAxis: LvNumericAxis(
        tickCount: _xTicks,
        showGridLines: _xGrid,
        showLabels: _xLabels,
        showAxisLine: _xLine,
      ),
      yAxis: _logY
          ? LvLogAxis(
              fitVisible: _fitY,
              tickCount: _yTicks,
              showGridLines: _yGrid,
              showLabels: _yLabels,
              showAxisLine: _yLine,
            )
          : LvNumericAxis(
              min: _yFromZero ? 0 : null,
              fitVisible: _fitY,
              tickCount: _yTicks,
              showGridLines: _yGrid,
              showLabels: _yLabels,
              showAxisLine: _yLine,
            ),
      series: <LvCartesianSeries>[
        for (int i = 0; i < data.length; i++) _seriesAt(i, data[i]),
      ],
      zoomBehavior: _zoom == null
          ? null
          : LvZoomBehavior(axes: _zoom!, mouseWheel: _mouseWheel),
      panBehavior: _pan == null ? null : LvPanBehavior(axes: _pan!),
      trackballBehavior: _trackball
          ? LvTrackballBehavior(
              showLine: _trackballLine,
              showMarkers: _trackballMarkers,
            )
          : null,
      tooltipBehavior: _tooltip ? const LvTooltipBehavior() : null,
      legend: _legend == null
          ? null
          : LvLegend(position: _legend!, toggleSeries: _legendToggles),
    );
    final List<Color>? palette = palettes[_palette];
    if (palette == null) {
      return chart;
    }
    final LvThemeData theme = LvTheme.of(context);
    return LvTheme(
      data: theme.copyWith(chart: theme.chart.copyWith(palette: palette)),
      child: chart,
    );
  }

  @override
  List<Widget> buildKnobs(BuildContext context) => <Widget>[
    KnobSection(
      title: 'Series',
      children: <Widget>[
        ChoiceKnob<SeriesKind>(
          label: 'Type',
          value: _kind,
          options: <SeriesKind, String>{
            for (final SeriesKind k in SeriesKind.values) k: k.label,
          },
          onChanged: (SeriesKind v) => update(() => _kind = v),
        ),
        ChoiceKnob<int>(
          label: 'Series',
          value: _seriesCount,
          options: const <int, String>{1: '1', 2: '2', 3: '3'},
          onChanged: (int v) => update(() => _seriesCount = v),
        ),
        ChoiceKnob<int>(
          label: 'Points per series',
          value: _points,
          options: _pointCounts,
          onChanged: (int v) => update(() => _points = v),
        ),
        ColorKnob(
          label: 'First series colour',
          value: _color,
          options: swatches,
          onChanged: (Color? v) => update(() => _color = v),
        ),
        if (_hasWidth)
          SliderKnob(
            label: _kind == SeriesKind.area ? 'Line width' : 'Width',
            value: _width,
            min: _kind == SeriesKind.area ? 0 : 0.5,
            max: 6,
            step: 0.5,
            onChanged: (double v) => update(() => _width = v),
          ),
        if (_kind == SeriesKind.step)
          ChoiceKnob<LvStepMode>(
            label: 'Step mode',
            value: _stepMode,
            options: const <LvStepMode, String>{
              LvStepMode.after: 'After',
              LvStepMode.before: 'Before',
              LvStepMode.middle: 'Middle',
            },
            onChanged: (LvStepMode v) => update(() => _stepMode = v),
          ),
        if (_kind == SeriesKind.line || _kind == SeriesKind.area)
          ChoiceKnob<LvDownsampling>(
            label: 'Downsampling',
            value: _downsampling,
            options: const <LvDownsampling, String>{
              LvDownsampling.minMax: 'Min-max',
              LvDownsampling.lttb: 'LTTB',
            },
            onChanged: (LvDownsampling v) => update(() => _downsampling = v),
          ),
        if (_kind == SeriesKind.bar)
          SliderKnob(
            label: 'Bar width',
            value: _widthFactor,
            min: 0.1,
            max: 1,
            step: 0.05,
            onChanged: (double v) => update(() => _widthFactor = v),
          ),
        if (_kind == SeriesKind.scatter) ...<Widget>[
          ChoiceKnob<LvMarkerShape>(
            label: 'Marker',
            value: _shape,
            options: const <LvMarkerShape, String>{
              LvMarkerShape.circle: 'Circle',
              LvMarkerShape.square: 'Square',
            },
            onChanged: (LvMarkerShape v) => update(() => _shape = v),
          ),
          SliderKnob(
            label: 'Marker size',
            value: _markerSize,
            min: 2,
            max: 16,
            step: 1,
            onChanged: (double v) => update(() => _markerSize = v),
          ),
        ],
      ],
    ),
    KnobSection(
      title: 'X axis',
      children: <Widget>[
        SliderKnob(
          label: 'About this many ticks',
          value: _xTicks.toDouble(),
          min: 2,
          max: 12,
          step: 1,
          onChanged: (double v) => update(() => _xTicks = v.round()),
        ),
        ToggleKnob(
          label: 'Grid lines',
          value: _xGrid,
          onChanged: (bool v) => update(() => _xGrid = v),
        ),
        ToggleKnob(
          label: 'Labels',
          value: _xLabels,
          onChanged: (bool v) => update(() => _xLabels = v),
        ),
        ToggleKnob(
          label: 'Axis line',
          value: _xLine,
          onChanged: (bool v) => update(() => _xLine = v),
        ),
      ],
    ),
    KnobSection(
      title: 'Y axis',
      children: <Widget>[
        ChoiceKnob<bool>(
          label: 'Scale',
          value: _logY,
          options: const <bool, String>{false: 'Linear', true: 'Log'},
          onChanged: (bool v) => update(() => _logY = v),
        ),
        ToggleKnob(
          label: 'Fit to the points in view',
          value: _fitY,
          onChanged: (bool v) => update(() => _fitY = v),
        ),
        if (!_logY)
          ToggleKnob(
            label: 'Start at zero',
            value: _yFromZero,
            onChanged: (bool v) => update(() => _yFromZero = v),
          ),
        SliderKnob(
          label: 'About this many ticks',
          value: _yTicks.toDouble(),
          min: 2,
          max: 12,
          step: 1,
          onChanged: (double v) => update(() => _yTicks = v.round()),
        ),
        ToggleKnob(
          label: 'Grid lines',
          value: _yGrid,
          onChanged: (bool v) => update(() => _yGrid = v),
        ),
        ToggleKnob(
          label: 'Labels',
          value: _yLabels,
          onChanged: (bool v) => update(() => _yLabels = v),
        ),
        ToggleKnob(
          label: 'Axis line',
          value: _yLine,
          onChanged: (bool v) => update(() => _yLine = v),
        ),
      ],
    ),
    KnobSection(
      title: 'Interaction',
      children: <Widget>[
        _AxesKnob(
          label: 'Zoom',
          value: _zoom,
          onChanged: (LvAxes? v) => update(() => _zoom = v),
        ),
        if (_zoom != null)
          ToggleKnob(
            label: 'Zoom with the mouse wheel',
            value: _mouseWheel,
            onChanged: (bool v) => update(() => _mouseWheel = v),
          ),
        _AxesKnob(
          label: 'Pan',
          value: _pan,
          onChanged: (LvAxes? v) => update(() => _pan = v),
        ),
        ToggleKnob(
          label: 'Trackball',
          value: _trackball,
          onChanged: (bool v) => update(() => _trackball = v),
        ),
        if (_trackball) ...<Widget>[
          ToggleKnob(
            label: 'Trackball line',
            value: _trackballLine,
            onChanged: (bool v) => update(() => _trackballLine = v),
          ),
          ToggleKnob(
            label: 'Trackball markers',
            value: _trackballMarkers,
            onChanged: (bool v) => update(() => _trackballMarkers = v),
          ),
        ],
        ToggleKnob(
          label: 'Tooltip',
          value: _tooltip,
          onChanged: (bool v) => update(() => _tooltip = v),
        ),
      ],
    ),
    KnobSection(
      title: 'Legend and theme',
      children: <Widget>[
        ChoiceKnob<LvLegendPosition?>(
          label: 'Legend',
          value: _legend,
          options: const <LvLegendPosition?, String>{
            null: 'None',
            LvLegendPosition.top: 'Top',
            LvLegendPosition.bottom: 'Bottom',
            LvLegendPosition.left: 'Left',
            LvLegendPosition.right: 'Right',
          },
          onChanged: (LvLegendPosition? v) => update(() => _legend = v),
        ),
        if (_legend != null)
          ToggleKnob(
            label: 'Tap an item to hide its series',
            value: _legendToggles,
            onChanged: (bool v) => update(() => _legendToggles = v),
          ),
        ChoiceKnob<String>(
          label: 'Palette',
          value: _palette,
          options: <String, String>{for (final String p in palettes.keys) p: p},
          onChanged: (String v) => update(() => _palette = v),
        ),
      ],
    ),
  ];

  Code? _axisCode(
    String type, {
    bool fromZero = false,
    bool fit = false,
    required int ticks,
    required bool grid,
    required bool labels,
    required bool line,
  }) {
    final Map<String, Code?> named = <String, Code?>{
      'min': fromZero ? const Lit('0') : null,
      'tickCount': ticks == 5 ? null : Lit('$ticks'),
      'fitVisible': fit ? const Lit('true') : null,
      'showLabels': labels ? null : const Lit('false'),
      'showGridLines': grid ? null : const Lit('false'),
      'showAxisLine': line ? null : const Lit('false'),
    };
    if (type == 'LvNumericAxis' && named.values.every((Code? c) => c == null)) {
      return null;
    }
    return Call(type, named: named);
  }

  Code _seriesCode(int i) {
    final Map<String, Code?> named = <String, Code?>{
      'data': Lit.variable('data${i + 1}'),
      'name': Lit.string('Series ${i + 1}'),
      'color': i == 0 && _color != null
          ? Lit('Color(${hexColor(_color!)})')
          : null,
    };
    final Code? width = _width == 2 ? null : Lit.number(_width);
    switch (_kind) {
      case SeriesKind.line:
        named['width'] = width;
        named['downsampling'] = _downsampling == LvDownsampling.lttb
            ? const Lit('LvDownsampling.lttb')
            : null;
      case SeriesKind.step:
        named['width'] = width;
        named['mode'] = _stepMode == LvStepMode.after
            ? null
            : Lit('LvStepMode.${_stepMode.name}');
      case SeriesKind.area:
        named['lineWidth'] = width;
        named['downsampling'] = _downsampling == LvDownsampling.lttb
            ? const Lit('LvDownsampling.lttb')
            : null;
      case SeriesKind.bar:
        named['widthFactor'] = (_widthFactor - 0.7).abs() < 1e-9
            ? null
            : Lit.number(_widthFactor);
      case SeriesKind.scatter:
        named['size'] = _markerSize == 6 ? null : Lit.number(_markerSize);
        named['shape'] = _shape == LvMarkerShape.circle
            ? null
            : const Lit('LvMarkerShape.square');
    }
    return Call(_kind.type, named: named);
  }

  static Code? _axesArg(LvAxes axes) =>
      axes == LvAxes.x ? null : Lit('LvAxes.${axes.name}');

  @override
  String code() {
    final Code chart = Call(
      'LvCartesianChart',
      named: <String, Code?>{
        'semanticLabel': Lit.string(_label),
        'xAxis': _axisCode(
          'LvNumericAxis',
          ticks: _xTicks,
          grid: _xGrid,
          labels: _xLabels,
          line: _xLine,
        ),
        'yAxis': _axisCode(
          _logY ? 'LvLogAxis' : 'LvNumericAxis',
          fromZero: !_logY && _yFromZero,
          fit: _fitY,
          ticks: _yTicks,
          grid: _yGrid,
          labels: _yLabels,
          line: _yLine,
        ),
        'series': ListOf('LvCartesianSeries', <Code>[
          for (int i = 0; i < _seriesCount; i++) _seriesCode(i),
        ]),
        'zoomBehavior': _zoom == null
            ? null
            : Call(
                'LvZoomBehavior',
                named: <String, Code?>{
                  'axes': _axesArg(_zoom!),
                  'mouseWheel': _mouseWheel ? null : const Lit('false'),
                },
              ),
        'panBehavior': _pan == null
            ? null
            : Call(
                'LvPanBehavior',
                named: <String, Code?>{'axes': _axesArg(_pan!)},
              ),
        'trackballBehavior': _trackball
            ? Call(
                'LvTrackballBehavior',
                named: <String, Code?>{
                  'showLine': _trackballLine ? null : const Lit('false'),
                  'showMarkers': _trackballMarkers ? null : const Lit('false'),
                },
              )
            : null,
        'tooltipBehavior': _tooltip ? const Call('LvTooltipBehavior') : null,
        'legend': _legend == null
            ? null
            : Call(
                'LvLegend',
                named: <String, Code?>{
                  'position': _legend == LvLegendPosition.bottom
                      ? null
                      : Lit('LvLegendPosition.${_legend!.name}'),
                  'toggleSeries': _legendToggles ? null : const Lit('false'),
                },
              ),
      },
    );
    final String data = <String>[
      for (int i = 0; i < _seriesCount; i++) 'data${i + 1}',
    ].join(', ');
    final String header =
        '// $data: your points, such as LvXYColumns(x: xs, y: ys) over\n'
        '// Float64Lists, or LvXYMapped over your own objects.\n';
    final List<Color>? palette = palettes[_palette];
    if (palette == null) {
      return '$header${printCode(chart)}';
    }
    final Code themed = Call(
      'LvTheme',
      named: <String, Code?>{
        'data': Call(
          'LvTheme.of(context).copyWith',
          constructor: false,
          named: <String, Code?>{
            'chart': Call(
              'LvTheme.of(context).chart.copyWith',
              constructor: false,
              named: <String, Code?>{
                'palette': ListOf('Color', <Code>[
                  for (final Color c in palette) Lit('Color(${hexColor(c)})'),
                ]),
              },
            ),
          },
        ),
        'child': chart,
      },
    );
    return '$header${printCode(themed)}';
  }
}

/// Which axes a behaviour works on, or none.
class _AxesKnob extends StatelessWidget {
  const _AxesKnob({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final LvAxes? value;
  final ValueChanged<LvAxes?> onChanged;

  @override
  Widget build(BuildContext context) => ChoiceKnob<LvAxes?>(
    label: label,
    value: value,
    options: const <LvAxes?, String>{
      null: 'Off',
      LvAxes.x: 'X',
      LvAxes.y: 'Y',
      LvAxes.both: 'Both',
    },
    onChanged: onChanged,
  );
}
