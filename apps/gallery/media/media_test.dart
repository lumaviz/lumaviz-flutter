// Renders the images and clips used in the READMEs, the docs site and the
// pub.dev screenshots. Not part of the test suite: run it through
// tool/make_media.sh, which turns the frames into MP4, GIF and WebP.
//
//   flutter test media/media_test.dart
//
// Images go to build/media/images/<name>.png and clip frames to
// build/media/frames/<clip>/f_0000.png, at 30 frames a second.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gallery/src/data.dart';
import 'package:lumaviz_gallery/src/demos/grid.dart';
import 'package:lumaviz_gallery/src/demos/renderers.dart';
import 'package:lumaviz_gallery/src/theme.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

const double _ratio = 2;
const String _font = 'Roboto';
const Duration _frame = Duration(microseconds: 33333);
final GlobalKey _frameKey = GlobalKey();
final String _out = '${Directory.current.path}/build/media';

void main() {
  setUpAll(_loadFonts);

  group('images', () {
    testWidgets('line-million', (WidgetTester tester) async {
      await _show(
        tester,
        title: '1,000,000 points, read in place',
        LvCartesianChart(
          trackballBehavior: const LvTrackballBehavior(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'Walk', data: _million, width: 1),
          ],
        ),
      );
      await _hover(tester, 0.62, 0.5);
      await _capture(tester, 'line-million');
    });

    testWidgets('line-area-step', (WidgetTester tester) async {
      await _show(tester, title: 'Line, area and step', _mixed());
      await _hover(tester, 0.58, 0.5);
      await _capture(tester, 'line-area-step');
    });

    testWidgets('line-area-step-dark', (WidgetTester tester) async {
      await _show(
        tester,
        title: 'Dark theme',
        colors: GalleryColors.dark,
        _mixed(),
      );
      await _hover(tester, 0.42, 0.5);
      await _capture(tester, 'line-area-step-dark');
    });

    testWidgets('bar', (WidgetTester tester) async {
      await _show(
        tester,
        title: 'Bars on a category axis',
        LvCartesianChart(
          xAxis: const LvCategoryAxis(labels: _months),
          tooltipBehavior: const LvTooltipBehavior(),
          series: <LvCartesianSeries>[LvBarSeries(name: 'Sales', data: _sales)],
        ),
      );
      await _hoverValue(tester, 6, 70);
      await _capture(tester, 'bar');
    });

    testWidgets('scatter', (WidgetTester tester) async {
      await _show(
        tester,
        title: '20,000 points in any order',
        LvCartesianChart(
          tooltipBehavior: const LvTooltipBehavior(),
          series: <LvCartesianSeries>[
            LvScatterSeries(name: 'Samples', data: _clusters, size: 4),
          ],
        ),
      );
      final int i = _nearestTo(_clusters, 66, 70);
      await _hoverValue(tester, _clusters.x[i], _clusters.y[i]);
      await _capture(tester, 'scatter');
    });

    testWidgets('time-axis', (WidgetTester tester) async {
      await _show(
        tester,
        title: 'A date-time axis over a List<DailyReading>',
        LvCartesianChart(
          xAxis: const LvDateTimeAxis(),
          trackballBehavior: const LvTrackballBehavior(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'Temperature', data: _temperature),
          ],
        ),
      );
      await _hover(tester, 0.55, 0.5);
      await _capture(tester, 'time-axis');
    });

    testWidgets('log-axis', (WidgetTester tester) async {
      await _show(
        tester,
        title: 'A log axis',
        LvCartesianChart(
          yAxis: const LvLogAxis(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'Users', data: _growth, width: 2),
          ],
        ),
      );
      await _capture(tester, 'log-axis');
    });

    testWidgets('live', (WidgetTester tester) async {
      final _Stream stream = _Stream()..advance(10);
      addTearDown(stream.dispose);
      await _show(tester, title: '3 × 1,000 points a second', stream.chart());
      await _capture(tester, 'live');
    });

    testWidgets('sparklines', (WidgetTester tester) async {
      await _show(
        tester,
        title: 'Sparklines',
        size: const Size(800, 360),
        const _Sparklines(),
      );
      await _capture(tester, 'sparklines');
    });

    testWidgets('custom-renderers', (WidgetTester tester) async {
      await _show(
        tester,
        title: 'Custom renderers: a gradient line and lollipops',
        LvCartesianChart(
          series: <LvCartesianSeries>[
            LvLineSeries(
              name: 'Trend',
              data: _trend,
              renderer: const GradientLineRenderer(),
            ),
            LvCustomSeries(
              name: 'Monthly',
              data: _monthly,
              renderer: const LollipopRenderer(),
            ),
          ],
        ),
      );
      await _capture(tester, 'custom-renderers');
    });

    testWidgets('radial-gauges', (WidgetTester tester) async {
      await _show(
        tester,
        title: 'Radial gauges',
        size: const Size(900, 360),
        const Row(
          children: <Widget>[
            Expanded(child: _Speedometer(speed: 128)),
            SizedBox(width: 24),
            Expanded(child: _Thermostat(setpoint: 21.5)),
            SizedBox(width: 24),
            Expanded(child: _Progress(progress: 0.72)),
          ],
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await _capture(tester, 'radial-gauges');
    });

    testWidgets('linear-gauges', (WidgetTester tester) async {
      await _show(
        tester,
        title: 'Linear gauges',
        size: const Size(800, 360),
        const _LinearGauges(fuel: 62, temperature: 18),
      );
      await tester.pump(const Duration(seconds: 1));
      await _capture(tester, 'linear-gauges');
    });

    testWidgets('grid', (WidgetTester tester) async {
      final LvGridController controller = LvGridController();
      addTearDown(controller.dispose);
      await _show(
        tester,
        title: '1,000,000 orders, sorted by total',
        size: _gridSize,
        _ordersGrid(_orders, controller),
      );
      controller.sortBy('total', ascending: false);
      await _settle(tester);
      // Select three rows from a tap and the keyboard, which shows the
      // focus ring.
      await tester.tap(find.byType(LvDataGrid<int>));
      await _gridKeys(tester, <LogicalKeyboardKey>[
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
      ]);
      await _capture(tester, 'grid');
    });

    testWidgets('grid-groups', (WidgetTester tester) async {
      final LvGridController controller = LvGridController();
      addTearDown(controller.dispose);
      await _show(
        tester,
        title: 'Grouped by status, searched for "lima"',
        size: _gridSize,
        _ordersGrid(_orders, controller),
      );
      controller
        ..search = 'lima'
        ..groupBy('status');
      await _settle(tester);
      controller.setGroupCollapsed('Delivered', true);
      controller.setGroupCollapsed('New', true);
      await _settle(tester);
      await _capture(tester, 'grid-groups');
    });

    testWidgets('grid-rtl-dark', (WidgetTester tester) async {
      final LvGridController controller = LvGridController();
      addTearDown(controller.dispose);
      await _show(
        tester,
        title: 'Right to left, in a dark theme',
        size: _gridSize,
        colors: GalleryColors.dark,
        Directionality(
          textDirection: TextDirection.rtl,
          child: _ordersGrid(_orders, controller),
        ),
      );
      controller.selectRows(<int>[2, 3]);
      await _settle(tester);
      await _capture(tester, 'grid-rtl-dark');
    });
  });

  group('clips', () {
    testWidgets('zoom-pan', (WidgetTester tester) async {
      final LvChartController controller = LvChartController();
      addTearDown(controller.dispose);
      await _show(
        tester,
        title: 'Zoom and pan over 1,000,000 points',
        LvCartesianChart(
          controller: controller,
          zoomBehavior: const LvZoomBehavior(),
          panBehavior: const LvPanBehavior(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'Walk', data: _million, width: 1),
          ],
        ),
      );
      // The y range follows the visible points through the controller, as
      // an app can do; the chart doesn't fit y to the visible x by itself.
      void fitY() {
        final (double a, double b) = controller.xRange!;
        final int from = math.max(0, a.floor());
        final int to = math.min(_million.length - 1, b.ceil());
        double lo = double.infinity, hi = -double.infinity;
        final Float64List ys = _million.y;
        for (int i = from; i <= to; i++) {
          final double y = ys[i];
          if (y < lo) lo = y;
          if (y > hi) hi = y;
        }
        final double pad = (hi - lo) * 0.08;
        controller.yRange = (lo - pad, hi + pad);
      }

      const double n = 999999;
      const double centre = 412000;
      const double narrow = 2000;
      controller.xRange = (0, n);
      fitY();
      final _Clip clip = _Clip(tester, 'zoom-pan');
      await clip.hold(0.6);
      // Zoom in towards the centre, exponentially, so it feels steady.
      await clip.run(3, (double t) {
        final double span = n * math.pow(narrow / n, _ease(t));
        final double c = n / 2 + (centre - n / 2) * _ease(t);
        controller.xRange = (c - span / 2, c + span / 2);
        fitY();
      });
      await clip.hold(0.5);
      await clip.run(2, (double t) {
        final double c = centre + 6000 * _ease(t);
        controller.xRange = (c - narrow / 2, c + narrow / 2);
        fitY();
      });
      await clip.hold(0.5);
      await clip.run(2, (double t) {
        final double span = narrow * math.pow(n / narrow, _ease(t));
        final double c0 = centre + 6000;
        final double c = c0 + (n / 2 - c0) * _ease(t);
        controller.xRange = (c - span / 2, c + span / 2);
        fitY();
      });
      await clip.hold(0.6);
    });

    testWidgets('live-stream', (WidgetTester tester) async {
      final _Stream stream = _Stream()..advance(10);
      addTearDown(stream.dispose);
      await _show(tester, title: '3 × 1,000 points a second', stream.chart());
      final _Clip clip = _Clip(tester, 'live-stream');
      await clip.run(6, (double t) => stream.advanceTo(10 + 6 * t));
    });

    testWidgets('trackball', (WidgetTester tester) async {
      await _show(tester, title: 'Trackball', _mixed());
      final TestGesture mouse = await _mouse(tester);
      final Rect box = tester.getRect(find.byType(LvCartesianChart).first);
      final _Clip clip = _Clip(tester, 'trackball');
      Future<void> sweep(double seconds, double from, double to) =>
          clip.run(seconds, (double t) async {
            final double f = from + (to - from) * _ease(t);
            await mouse.moveTo(
              Offset(box.left + box.width * f, box.top + box.height * 0.5),
            );
          });
      await sweep(0.01, 0.15, 0.15);
      await sweep(2.5, 0.15, 0.9);
      await sweep(2.5, 0.9, 0.3);
      await clip.hold(0.5);
    });

    testWidgets('grid-scroll', (WidgetTester tester) async {
      final LvGridController controller = LvGridController();
      final ScrollController vertical = ScrollController();
      final ScrollController horizontal = ScrollController();
      addTearDown(controller.dispose);
      addTearDown(vertical.dispose);
      addTearDown(horizontal.dispose);
      await _show(
        tester,
        title: 'Scroll, sort and group 1,000,000 rows',
        _ordersGrid(
          _orders,
          controller,
          vertical: vertical,
          horizontal: horizontal,
        ),
      );
      final _Clip clip = _Clip(tester, 'grid-scroll');
      await clip.hold(0.6);
      // Down through the million rows and back, steadily at each end.
      final double end = vertical.position.maxScrollExtent;
      await clip.run(2.5, (double t) => vertical.jumpTo(end * _ease(t)));
      await clip.hold(0.5);
      await clip.run(1.5, (double t) => vertical.jumpTo(end * (1 - _ease(t))));
      await clip.hold(0.3);
      final double across = horizontal.position.maxScrollExtent;
      await clip.run(1, (double t) => horizontal.jumpTo(across * _ease(t)));
      await clip.run(
        1,
        (double t) => horizontal.jumpTo(across * (1 - _ease(t))),
      );
      await clip.hold(0.3);
      // Sort by customer, both ways, then group by status; the isolate's
      // work runs between the frames.
      Future<void> settle(double t) => tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.tap(find.text('Customer'));
      await clip.run(2, settle);
      await tester.tap(find.text('Customer'));
      await clip.run(2, settle);
      controller.groupBy('status');
      await clip.run(1.5, settle);
      controller.setGroupCollapsed('New', true);
      await clip.run(0.4, settle);
      controller.setGroupCollapsed('Paid', true);
      await clip.run(1, settle);
    });

    testWidgets('gauges', (WidgetTester tester) async {
      final ValueNotifier<double> speed = ValueNotifier<double>(0);
      final ValueNotifier<double> fuel = ValueNotifier<double>(90);
      addTearDown(speed.dispose);
      addTearDown(fuel.dispose);
      await _show(
        tester,
        title: 'Pointers animate; only the pointer layer repaints',
        size: const Size(800, 360),
        Row(
          children: <Widget>[
            Expanded(
              child: ValueListenableBuilder<double>(
                valueListenable: speed,
                builder: (_, double v, _) => _Speedometer(speed: v),
              ),
            ),
            const SizedBox(width: 32),
            Expanded(
              child: ValueListenableBuilder<double>(
                valueListenable: fuel,
                builder: (_, double v, _) => Center(child: _Fuel(fuel: v)),
              ),
            ),
          ],
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final _Clip clip = _Clip(tester, 'gauges');
      await clip.hold(0.4);
      for (final (double s, double f) in <(double, double)>[
        (120, 70),
        (175, 45),
        (90, 20),
        (150, 100),
      ]) {
        speed.value = s;
        fuel.value = f;
        await clip.hold(1.1);
      }
    });
  });
}

// --- Hosting and capture -------------------------------------------------

Future<void> _loadFonts() async {
  final String fonts = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final String root)
      '$root/bin/cache/artifacts/material_fonts',
    '${File(Platform.resolvedExecutable).parent.parent.parent.path}'
        '/material_fonts',
  ].firstWhere((String p) => Directory(p).existsSync());
  final FontLoader loader = FontLoader(_font);
  for (final String face in <String>['Regular', 'Medium', 'Bold']) {
    final Uint8List bytes = File('$fonts/Roboto-$face.ttf').readAsBytesSync();
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

TextStyle _withFont(TextStyle s) => s.copyWith(fontFamily: _font);

LvThemeData _themed(LvThemeData t) => t.copyWith(
  chart: t.chart.copyWith(
    labelStyle: _withFont(t.chart.labelStyle),
    tooltipTextStyle: _withFont(t.chart.tooltipTextStyle),
    legendTextStyle: _withFont(t.chart.legendTextStyle),
  ),
  gauge: t.gauge.copyWith(labelStyle: _withFont(t.gauge.labelStyle)),
  grid: t.grid.copyWith(
    headerTextStyle: _withFont(t.grid.headerTextStyle),
    cellTextStyle: _withFont(t.grid.cellTextStyle),
  ),
);

Future<void> _show(
  WidgetTester tester,
  Widget child, {
  String? title,
  Size size = const Size(800, 450),
  GalleryColors colors = GalleryColors.light,
}) async {
  tester.view.devicePixelRatio = _ratio;
  tester.view.physicalSize = size * _ratio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: LvTheme(
        data: _themed(colors.components),
        child: DefaultTextStyle(
          style: TextStyle(fontFamily: _font, fontSize: 14, color: colors.text),
          child: RepaintBoundary(
            key: _frameKey,
            child: ColoredBox(
              color: colors.surface,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (title != null) ...<Widget>[
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Expanded(child: child),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<TestGesture> _mouse(WidgetTester tester) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

/// Hovers the mouse at a fraction of the chart's box.
Future<void> _hover(WidgetTester tester, double fx, double fy) async {
  final Rect box = tester.getRect(find.byType(LvCartesianChart).first);
  final TestGesture mouse = await _mouse(tester);
  await mouse.moveTo(
    Offset(box.left + box.width * fx, box.top + box.height * fy),
  );
  await tester.pump();
}

/// Hovers the mouse over a data value.
Future<void> _hoverValue(WidgetTester tester, double x, double y) async {
  final RenderLvCartesianChart chart = tester.allRenderObjects
      .whereType<RenderLvCartesianChart>()
      .first;
  final Offset at = chart.localToGlobal(Offset(chart.mapX(x), chart.mapY(y)));
  final TestGesture mouse = await _mouse(tester);
  await mouse.moveTo(at);
  await tester.pump();
}

/// Wide enough for every column of [_ordersGrid].
const Size _gridSize = Size(960, 480);

/// The gallery's orders grid, as on its Data grid page.
Widget _ordersGrid(
  OrderData data,
  LvGridController controller, {
  ScrollController? vertical,
  ScrollController? horizontal,
}) => LvDataGrid<int>.indexed(
  rowCount: data.length,
  columns: data.columns(),
  cellValue: data.cellValue,
  controller: controller,
  pinnedColumns: 1,
  headerGroups: OrderData.headerGroups,
  verticalController: vertical,
  horizontalController: horizontal,
  selection: const LvGridSelectionBehavior(mode: LvGridSelectionMode.multiple),
);

/// Lets a sort, filter or grouping finish: its slices run after frames,
/// and its isolate between them.
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 150; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

Future<void> _gridKeys(
  WidgetTester tester,
  List<LogicalKeyboardKey> keys,
) async {
  for (final LogicalKeyboardKey key in keys) {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }
}

Future<void> _capture(WidgetTester tester, String name, {String? dir}) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_frameKey));
  final ByteData? bytes = await tester.runAsync<ByteData?>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: _ratio);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return data;
  });
  File('${dir ?? '$_out/images'}/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

double _ease(double t) =>
    t < 0.5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;

/// Writes one PNG per frame at 30 frames a second.
class _Clip {
  _Clip(this.tester, String name) : dir = '$_out/frames/$name' {
    final Directory d = Directory(dir);
    if (d.existsSync()) d.deleteSync(recursive: true);
  }

  final WidgetTester tester;
  final String dir;
  int _count = 0;

  Future<void> _shot() async {
    await _capture(tester, 'f_${'$_count'.padLeft(4, '0')}', dir: dir);
    _count++;
  }

  /// Calls [step] with t from 0 to 1 over [seconds], a frame at a time.
  Future<void> run(
    double seconds,
    FutureOr<void> Function(double t) step,
  ) async {
    final int frames = math.max(1, (seconds * 30).round());
    for (int i = 0; i < frames; i++) {
      await step(frames == 1 ? 1 : i / (frames - 1));
      await tester.pump(_frame);
      await _shot();
    }
  }

  Future<void> hold(double seconds) => run(seconds, (_) => null);
}

// --- Data -----------------------------------------------------------------

final LvXYColumns _million = randomWalk(1000000, step: 0.8);
final OrderData _orders = OrderData(1000000);
final LvXYColumns _demand = randomWalk(400, seed: 2, start: 40, step: 4);
final LvXYColumns _capacity = randomWalk(400, seed: 3, start: 60, step: 4);
final LvXYIndexed _targets = LvXYIndexed(
  length: 5,
  x: (int i) => i * 100.0,
  y: (int i) => 30.0 + i * 8,
);
final LvXYColumns _clusters = clusters(20000);
final LvXYMapped<DailyReading> _temperature = LvXYMapped<DailyReading>(
  dailyReadings(DateTime(2026)),
  x: (DailyReading r) => r.day.millisecondsSinceEpoch.toDouble(),
  y: (DailyReading r) => r.value,
);
final LvXYIndexed _growth = LvXYIndexed(
  length: 40,
  x: (int i) => i.toDouble(),
  y: (int i) => 1.0 * (1 << (i ~/ 2)) * (1 + (i % 2) * 0.4),
);
const List<String> _months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const List<double> _salesValues = <double>[
  42, 38, 51, 60, 58, 71, 80, 77, 65, 59, 66, 90, //
];
final LvXYIndexed _sales = LvXYIndexed(
  length: _salesValues.length,
  x: (int i) => i.toDouble(),
  y: (int i) => _salesValues[i],
);
final LvXYColumns _trend = randomWalk(2000, seed: 11, start: 50, step: 1.5);
final LvXYIndexed _monthly = LvXYIndexed(
  length: 12,
  x: (int i) => 80.0 + i * 160,
  y: (int i) => 30 + 25 * math.sin(i / 2) + i * 2,
);

int _nearestTo(LvXYColumns d, double x, double y) {
  int best = 0;
  double bestD = double.infinity;
  for (int i = 0; i < d.length; i++) {
    final double dx = d.x[i] - x, dy = d.y[i] - y;
    final double dd = dx * dx + dy * dy;
    if (dd < bestD) {
      bestD = dd;
      best = i;
    }
  }
  return best;
}

LvCartesianChart _mixed() => LvCartesianChart(
  legend: const LvLegend(),
  trackballBehavior: const LvTrackballBehavior(),
  series: <LvCartesianSeries>[
    LvAreaSeries(name: 'Capacity', data: _capacity, baseline: 0),
    LvLineSeries(name: 'Demand', data: _demand, width: 2),
    LvStepLineSeries(name: 'Target', data: _targets, width: 2),
  ],
);

/// Three sensors at 1,000 points a second each, fed by hand so a clip
/// can step through time a frame at a time.
class _Stream {
  static const int rate = 1000;
  final List<LvSeriesController> sensors = <LvSeriesController>[
    for (int i = 0; i < 3; i++) LvSeriesController(capacity: 30 * rate),
  ];
  final math.Random _random = math.Random(9);
  final Float64List _walks = Float64List(3);
  int _sent = 0;

  void advance(double seconds) => advanceTo(_sent / rate + seconds);

  void advanceTo(double seconds) {
    final int due = (seconds * rate).round();
    final int count = due - _sent;
    if (count <= 0) return;
    final Float64List xs = Float64List(count);
    for (int i = 0; i < count; i++) {
      xs[i] = (_sent + i) / rate;
    }
    for (int s = 0; s < sensors.length; s++) {
      final Float64List ys = Float64List(count);
      double walk = _walks[s];
      for (int i = 0; i < count; i++) {
        walk += (_random.nextDouble() - 0.5) * 0.4;
        walk *= 0.999;
        ys[i] = walk + s * 4 + (_random.nextDouble() - 0.5);
      }
      _walks[s] = walk;
      sensors[s].appendAll(xs, ys);
    }
    _sent = due;
  }

  LvCartesianChart chart() => LvCartesianChart(
    legend: const LvLegend(),
    followBehavior: const LvFollowBehavior(span: 10),
    series: <LvCartesianSeries>[
      for (int s = 0; s < sensors.length; s++)
        LvLineSeries(name: 'Sensor ${s + 1}', data: sensors[s].data),
    ],
  );

  void dispose() {
    for (final LvSeriesController c in sensors) {
      c.dispose();
    }
  }
}

// --- Scenes -----------------------------------------------------------------

class _Sparklines extends StatelessWidget {
  const _Sparklines();

  static Float64List _row(int seed) {
    final math.Random r = math.Random(seed);
    double v = 50;
    return Float64List.fromList(<double>[
      for (int i = 0; i < 60; i++) v += (r.nextDouble() - 0.45) * 6,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final List<(String, Float64List, LvSparkline Function(Float64List))> rows =
        <(String, Float64List, LvSparkline Function(Float64List))>[
          (
            'Revenue',
            _row(1),
            (Float64List ys) => LvSparkline.values(
              ys,
              markers: const LvSparklineMarkers(
                high: true,
                low: true,
                last: true,
              ),
            ),
          ),
          (
            'Visitors',
            _row(2),
            (Float64List ys) => LvSparkline.values(
              ys,
              kind: LvSparklineKind.area,
              baseline: null,
              referenceLine: const LvSparklineReferenceLine.average(),
            ),
          ),
          (
            'Orders',
            _row(3),
            (Float64List ys) =>
                LvSparkline.values(ys, kind: LvSparklineKind.bar),
          ),
        ];
    return Column(
      children: <Widget>[
        for (final (
              String name,
              Float64List ys,
              LvSparkline Function(Float64List) make,
            )
            in rows)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 110,
                    child: Text(name, style: const TextStyle(fontSize: 15)),
                  ),
                  SizedBox(
                    width: 90,
                    child: Text(
                      ys.last.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(child: make(ys)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

const TextStyle _big = TextStyle(fontSize: 22, fontWeight: FontWeight.w500);

class _Speedometer extends StatelessWidget {
  const _Speedometer({required this.speed});

  final double speed;

  @override
  Widget build(BuildContext context) => LvRadialGauge(
    axes: const <LvArcAxis>[
      LvArcAxis(
        max: 200,
        ranges: <LvRangeBand>[
          LvRangeBand(from: 0, to: 120),
          LvRangeBand(from: 120, to: 160),
          LvRangeBand(from: 160, to: 200),
        ],
      ),
    ],
    pointers: <LvPointer>[LvGaugeNeedle(value: speed)],
    annotations: <LvRadialAnnotation>[
      LvRadialAnnotation(
        angle: 180,
        radius: 0.45,
        child: Text('${speed.round()} km/h', style: _big),
      ),
    ],
  );
}

class _Thermostat extends StatelessWidget {
  const _Thermostat({required this.setpoint});

  final double setpoint;

  @override
  Widget build(BuildContext context) => LvRadialGauge(
    axes: const <LvArcAxis>[
      LvArcAxis(min: 10, max: 30, startAngle: -120, sweepAngle: 240),
    ],
    pointers: <LvPointer>[
      LvGaugeBar(value: setpoint, strokeCap: StrokeCap.round),
      LvGaugeMarker(value: setpoint, size: 22),
    ],
    annotations: <LvRadialAnnotation>[
      LvRadialAnnotation(
        child: Text('${setpoint.toStringAsFixed(1)} °C', style: _big),
      ),
    ],
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) => LvRadialGauge(
    axes: const <LvArcAxis>[
      LvArcAxis(
        max: 1,
        startAngle: 0,
        sweepAngle: 360,
        showTicks: false,
        showLabels: false,
        lineWidth: 14,
      ),
    ],
    pointers: <LvPointer>[
      LvGaugeBar(value: progress, strokeCap: StrokeCap.round),
    ],
    annotations: <LvRadialAnnotation>[
      LvRadialAnnotation(
        child: Text('${(progress * 100).round()}%', style: _big),
      ),
    ],
  );
}

class _Fuel extends StatelessWidget {
  const _Fuel({required this.fuel});

  final double fuel;

  @override
  Widget build(BuildContext context) => LvLinearGauge(
    axes: const <LvLinearAxis>[
      LvLinearAxis(
        ranges: <LvRangeBand>[
          LvRangeBand(from: 0, to: 15, color: Color(0xFFD55E00)),
        ],
      ),
    ],
    pointers: <LvPointer>[
      LvGaugeBar(value: fuel, offset: 10, thickness: 8),
      const LvGaugeMarker(
        value: 25,
        shape: LvGaugeMarkerShape.triangle,
        offset: -10,
        size: 12,
      ),
    ],
  );
}

class _LinearGauges extends StatelessWidget {
  const _LinearGauges({required this.fuel, required this.temperature});

  final double fuel;
  final double temperature;

  static const TextStyle _label = TextStyle(
    fontSize: 13,
    color: Color(0xFF4B5563),
  );

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Expanded(
        flex: 3,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Fuel: ranges, a bar and a target marker',
              style: _label,
            ),
            _Fuel(fuel: fuel),
            const Text('Volume: a draggable marker', style: _label),
            const LvLinearGauge(
              axes: <LvLinearAxis>[LvLinearAxis(max: 100)],
              pointers: <LvPointer>[
                LvGaugeBar(value: 40, thickness: 6),
                LvGaugeMarker(value: 40, size: 18),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(width: 48),
      SizedBox(
        width: 120,
        child: Column(
          children: <Widget>[
            const Text('°C', style: _label),
            const SizedBox(height: 8),
            Expanded(
              child: LvLinearGauge(
                orientation: Axis.vertical,
                axes: const <LvLinearAxis>[
                  LvLinearAxis(
                    min: -10,
                    max: 40,
                    ranges: <LvRangeBand>[
                      LvRangeBand(from: -10, to: 0, color: Color(0xFF56B4E9)),
                      LvRangeBand(from: 30, to: 40, color: Color(0xFFD55E00)),
                    ],
                  ),
                ],
                pointers: <LvPointer>[
                  LvGaugeBar(value: temperature, thickness: 10, offset: -14),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
