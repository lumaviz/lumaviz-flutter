import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_gauges/src/linear_geometry.dart';

const LvGaugeThemeData _theme = LvGaugeThemeData();

/// The lanes of [axes] and [pointers], with labels needing [labels] room.
LinearMetrics _layout(
  List<LvLinearAxis> axes, {
  List<LvPointer> pointers = const <LvPointer>[],
  List<LabelRoom>? labels,
  Axis orientation = Axis.horizontal,
  double spacing = 16,
}) => layoutLinear(
  axes: axes,
  pointers: pointers,
  theme: _theme,
  labels:
      labels ??
      <LabelRoom>[for (final LvLinearAxis _ in axes) (across: 0, along: 0)],
  orientation: orientation,
  spacing: spacing,
);

void main() {
  group('direction', () {
    test('horizontal axes follow the text direction, vertical ones go up', () {
      const LvLinearAxis axis = LvLinearAxis();
      const LvLinearAxis inverted = LvLinearAxis(inverted: true);
      expect(isReversed(axis, Axis.horizontal, TextDirection.ltr), isFalse);
      expect(isReversed(axis, Axis.horizontal, TextDirection.rtl), isTrue);
      expect(isReversed(inverted, Axis.horizontal, TextDirection.ltr), isTrue);
      expect(isReversed(inverted, Axis.horizontal, TextDirection.rtl), isFalse);
      expect(isReversed(axis, Axis.vertical, TextDirection.ltr), isTrue);
      expect(isReversed(axis, Axis.vertical, TextDirection.rtl), isTrue);
      expect(isReversed(inverted, Axis.vertical, TextDirection.ltr), isFalse);
    });
  });

  group('LinearAxisScale', () {
    test('has the ticks, labels and steps of its axis', () {
      final LinearAxisScale scale = LinearAxisScale(
        const LvLinearAxis(min: -20, max: 40, tickCount: 6),
        reversed: true,
      );
      expect(scale.reversed, isTrue);
      expect(scale.ticks, <double>[-20, -10, 0, 10, 20, 30, 40]);
      expect(scale.minorStep, 2);
      expect(scale.fractionOf(10), 0.5);
      expect(scale.fractionOf(100), 1);
      expect(scale.valueAt(0.25), -5);
      expect(scale.format(-10), '-10');
      expect(scale.formatter, isNull);
    });
  });

  group('LinearFrame', () {
    const LinearFrame across = LinearFrame(Axis.horizontal, 10, 210, <double>[
      50,
    ]);
    const LinearFrame upright = LinearFrame(Axis.vertical, 10, 110, <double>[
      30,
    ]);

    test('maps fractions along its lines, either way', () {
      expect(across.length, 200);
      expect(across.along(0, false), 10);
      expect(across.along(0.25, false), 60);
      expect(across.along(0.25, true), 160);
      expect(upright.along(0, true), 110);
      expect(upright.along(1, true), 10);
    });

    test('turns positions back into fractions, clamped', () {
      expect(across.fractionAt(const Offset(60, 0), false), 0.25);
      expect(across.fractionAt(const Offset(60, 0), true), 0.75);
      expect(across.fractionAt(const Offset(-50, 0), false), 0);
      expect(across.fractionAt(const Offset(500, 0), false), 1);
      expect(upright.fractionAt(const Offset(999, 35), true), 0.75);
      const LinearFrame empty = LinearFrame(Axis.horizontal, 5, 5, <double>[]);
      expect(empty.fractionAt(const Offset(5, 0), false), 0);
    });

    test('puts main and cross coordinates on the right screen axes', () {
      expect(across.point(60, 50), const Offset(60, 50));
      expect(upright.point(60, 30), const Offset(30, 60));
    });

    test('finds where each pointer is grabbed', () {
      final LinearAxisScale scale = LinearAxisScale(
        const LvLinearAxis(lineWidth: 10),
        reversed: false,
      );
      (Offset, double) at(LvPointer p) =>
          linearHandle(across, scale, 0, p, p.value, 6);
      expect(at(const LvGaugeMarker(value: 25, size: 12, offset: 4)), (
        const Offset(60, 54),
        6.0,
      ));
      // A bar takes its axis's line width.
      expect(at(const LvGaugeBar(value: 50)), (const Offset(110, 50), 5.0));
      expect(at(const LvGaugeBar(value: 50, thickness: 4, offset: -2)), (
        const Offset(110, 48),
        2.0,
      ));
      // Needles are radial, but would sit on the line.
      expect(at(const LvGaugeNeedle(value: 100)), (const Offset(210, 50), 0.0));
    });
  });

  group('tickSpan and labelStart', () {
    test('ticks start at the line edge on their side, or cross it', () {
      expect(tickSpan(LvGaugeTickPosition.inside, 6, 8), (3.0, 11.0));
      expect(tickSpan(LvGaugeTickPosition.outside, 6, 8), (-11.0, -3.0));
      expect(tickSpan(LvGaugeTickPosition.cross, 6, 8), (-7.0, 7.0));
    });

    test('labels clear the line, the ticks on their side and a gap', () {
      double start(
        LvGaugeTickPosition ticks,
        LvGaugeLabelPosition labels, {
        bool showTicks = true,
      }) => labelStart(
        LvLinearAxis(tickPosition: ticks, labelPosition: labels),
        6,
        _theme,
        showTicks,
      );
      const LvGaugeLabelPosition inside = LvGaugeLabelPosition.inside;
      const LvGaugeLabelPosition outside = LvGaugeLabelPosition.outside;
      expect(start(LvGaugeTickPosition.inside, inside), 3 + 8 + 4);
      expect(start(LvGaugeTickPosition.inside, outside), 3 + 4);
      expect(start(LvGaugeTickPosition.outside, outside), 3 + 8 + 4);
      expect(start(LvGaugeTickPosition.outside, inside), 3 + 4);
      expect(start(LvGaugeTickPosition.cross, inside), 3 + 4 + 4);
      expect(start(LvGaugeTickPosition.cross, outside), 3 + 4 + 4);
      expect(
        start(LvGaugeTickPosition.inside, inside, showTicks: false),
        3 + 4,
      );
    });
  });

  group('layoutLinear', () {
    test('a lane holds the line, its ticks and its labels', () {
      final LinearMetrics m = _layout(
        const <LvLinearAxis>[LvLinearAxis()],
        labels: const <LabelRoom>[(across: 11, along: 16.5)],
      );
      expect(m.lanes.single, (outside: 3.0, inside: 3 + 8 + 4 + 11.0));
      expect(m.endPad, 16.5);
      expect(m.thickness, 29);
    });

    test('ticks and labels can sit outside or across the line', () {
      final LinearMetrics m = _layout(
        const <LvLinearAxis>[
          LvLinearAxis(
            tickPosition: LvGaugeTickPosition.outside,
            labelPosition: LvGaugeLabelPosition.outside,
          ),
          LvLinearAxis(tickPosition: LvGaugeTickPosition.cross),
          LvLinearAxis(
            tickPosition: LvGaugeTickPosition.outside,
            showLabels: false,
          ),
        ],
        labels: const <LabelRoom>[
          (across: 10, along: 5),
          (across: 10, along: 5),
          (across: 0, along: 0),
        ],
      );
      expect(m.lanes[0], (outside: 3 + 8 + 4 + 10.0, inside: 3.0));
      expect(m.lanes[1], (outside: 7.0, inside: 3 + 4 + 4 + 10.0));
      expect(m.lanes[2], (outside: 11.0, inside: 3.0));
    });

    test('hidden or missing ticks take no room', () {
      final LinearMetrics m = _layout(const <LvLinearAxis>[
        LvLinearAxis(showTicks: false),
        LvLinearAxis(tickCount: 0, lineWidth: 2),
        LvLinearAxis(
          minorTickCount: 0,
          tickPosition: LvGaugeTickPosition.cross,
        ),
      ]);
      expect(m.lanes[0], (outside: 3.0, inside: 3.0));
      expect(m.lanes[1], (outside: 1.0, inside: 1.0));
      expect(m.lanes[2], (outside: 7.0, inside: 7.0));
    });

    test('bands, bars and markers widen their lane', () {
      final LinearMetrics m = _layout(
        const <LvLinearAxis>[
          LvLinearAxis(
            showTicks: false,
            ranges: <LvRangeBand>[
              LvRangeBand(from: 0, to: 10, thickness: 10, offset: -10),
            ],
          ),
          LvLinearAxis(showTicks: false, lineWidth: 4),
        ],
        pointers: const <LvPointer>[
          LvGaugeBar(value: 1, axisIndex: 1, thickness: 12, offset: 20),
          LvGaugeMarker(value: 1, size: 20, offset: 14),
          LvGaugeNeedle(value: 1, axisIndex: 1, length: 1),
        ],
      );
      expect(m.lanes[0], (outside: 15.0, inside: 24.0));
      expect(m.lanes[1], (outside: 2.0, inside: 26.0));
      // The marker's half size keeps it inside the gauge at either end.
      expect(m.endPad, 10);
    });

    test('round and square bar ends pad the line ends', () {
      LinearMetrics bar(StrokeCap cap) => _layout(
        const <LvLinearAxis>[LvLinearAxis()],
        pointers: <LvPointer>[
          LvGaugeBar(value: 1, thickness: 14, strokeCap: cap),
        ],
      );
      expect(bar(StrokeCap.butt).endPad, 0);
      expect(bar(StrokeCap.round).endPad, 7);
      expect(bar(StrokeCap.square).endPad, 7);
    });
  });

  group('LinearMetrics', () {
    final LinearMetrics two = _layout(const <LvLinearAxis>[
      LvLinearAxis(showTicks: false),
      LvLinearAxis(showTicks: false, lineWidth: 10),
    ], spacing: 4);

    test('stacks lanes in order, centred across the box', () {
      expect(two.thickness, 6 + 4 + 10);
      final LinearFrame frame = two.frame(const Size(200, 100));
      expect(frame.start, 0);
      expect(frame.end, 200);
      expect(frame.lines, <double>[40 + 3, 40 + 6 + 4 + 5]);

      final LinearMetrics padded = _layout(
        const <LvLinearAxis>[LvLinearAxis(showTicks: false)],
        labels: const <LabelRoom>[(across: 0, along: 12)],
        orientation: Axis.vertical,
      );
      // Labels with no room across still pad nothing: there are none.
      expect(padded.endPad, 0);
      final LinearMetrics labelled = _layout(
        const <LvLinearAxis>[LvLinearAxis(showTicks: false)],
        labels: const <LabelRoom>[(across: 10, along: 12)],
        orientation: Axis.vertical,
      );
      final LinearFrame upright = labelled.frame(const Size(100, 300));
      expect(upright.start, 12);
      expect(upright.end, 288);
      expect(upright.lines.single, (100 - 3 - 3 - 4 - 10) / 2 + 3);
    });

    test('never lets the ends cross on a short gauge', () {
      final LinearMetrics m = _layout(
        const <LvLinearAxis>[LvLinearAxis()],
        pointers: const <LvPointer>[LvGaugeMarker(value: 1, size: 40)],
      );
      final LinearFrame frame = m.frame(const Size(30, 50));
      expect(frame.start, 15);
      expect(frame.end, 15);
    });

    test('fills its length and takes its thickness', () {
      expect(
        two.sizeFor(const BoxConstraints(maxWidth: 300, maxHeight: 300)),
        const Size(300, 20),
      );
      expect(
        two.sizeFor(const BoxConstraints.tightFor(width: 300, height: 90)),
        const Size(300, 90),
      );
      expect(
        two.sizeFor(const BoxConstraints()),
        const Size(LinearMetrics.defaultLength, 20),
      );
      final LinearMetrics upright = _layout(const <LvLinearAxis>[
        LvLinearAxis(showTicks: false),
      ], orientation: Axis.vertical);
      expect(
        upright.sizeFor(const BoxConstraints(maxWidth: 300, maxHeight: 200)),
        const Size(6, 200),
      );
      expect(
        upright.sizeFor(const BoxConstraints()),
        const Size(6, LinearMetrics.defaultLength),
      );
    });

    test('has value equality', () {
      final LinearMetrics same = _layout(const <LvLinearAxis>[
        LvLinearAxis(showTicks: false),
        LvLinearAxis(showTicks: false, lineWidth: 10),
      ], spacing: 4);
      expect(same, two);
      expect(same.hashCode, two.hashCode);
      expect(
        _layout(const <LvLinearAxis>[
          LvLinearAxis(showTicks: false),
          LvLinearAxis(showTicks: false, lineWidth: 10),
        ], spacing: 5),
        isNot(two),
      );
      expect(
        _layout(
          const <LvLinearAxis>[
            LvLinearAxis(showTicks: false),
            LvLinearAxis(showTicks: false, lineWidth: 10),
          ],
          spacing: 4,
          orientation: Axis.vertical,
        ),
        isNot(two),
      );
    });
  });

  test('measureLabels measures every label, as the face lays it out', () {
    const TextStyle style = TextStyle(fontSize: 10);
    final List<LabelRoom> across = measureLabels(
      const <LvLinearAxis>[
        LvLinearAxis(),
        LvLinearAxis(showLabels: false),
        LvLinearAxis(tickCount: 0),
        LvLinearAxis(labelStyle: TextStyle(fontSize: 20), max: 5, tickCount: 5),
      ],
      Axis.horizontal,
      style,
      TextScaler.noScaling,
      TextDirection.ltr,
    );
    // The test font draws each character as a square of the font size.
    expect(across[0], (across: 10.0, along: 15.0));
    expect(across[1], (across: 0.0, along: 0.0));
    expect(across[2], (across: 0.0, along: 0.0));
    expect(across[3], (across: 20.0, along: 10.0));

    final List<LabelRoom> upright = measureLabels(
      const <LvLinearAxis>[
        LvLinearAxis(formatter: LvNumberFormatter(suffix: ' %')),
      ],
      Axis.vertical,
      style,
      const TextScaler.linear(2),
      TextDirection.ltr,
    );
    // "100 %" at twice the size is 100 wide; labels are 20 high.
    expect(upright.single, (across: 100.0, along: 10.0));
  });
}
