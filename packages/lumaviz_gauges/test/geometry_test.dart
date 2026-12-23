import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_gauges/src/geometry.dart';

void _expectOffset(Offset actual, Offset expected) {
  expect(actual.dx, closeTo(expected.dx, 1e-9));
  expect(actual.dy, closeTo(expected.dy, 1e-9));
}

void main() {
  group('angles', () {
    test('turn the API angle into canvas radians and back', () {
      expect(canvasRadians(90), 0);
      expect(canvasRadians(0), closeTo(-math.pi / 2, 1e-12));
      expect(radians(180), closeTo(math.pi, 1e-12));
      _expectOffset(direction(0), const Offset(0, -1));
      _expectOffset(direction(90), const Offset(1, 0));
      _expectOffset(direction(180), const Offset(0, 1));
      expect(angleOf(const Offset(0, -1)), 0);
      expect(angleOf(const Offset(1, 0)), 90);
      expect(angleOf(const Offset(-1, 0)), -90);
      expect(angleOf(const Offset(0, 1)), 180);
    });
  });

  group('ArcScale', () {
    test('maps values to angles, clamped to the axis', () {
      final ArcScale scale = ArcScale(const LvArcAxis());
      expect(scale.angleOf(0), -135);
      expect(scale.angleOf(50), 0);
      expect(scale.angleOf(100), 135);
      expect(scale.angleOf(150), 135);
      expect(scale.clamp(-5), 0);
      expect(scale.valueAt(0.25), 25);
      expect(scale.valueAt(2), 100);
    });

    test('puts nice major and minor ticks on the axis', () {
      final ArcScale scale = ArcScale(const LvArcAxis());
      expect(scale.step, 10);
      expect(scale.ticks, <double>[0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100]);
      expect(scale.minorTicks, hasLength(40));
      expect(scale.minorTicks.take(5), <double>[2, 4, 6, 8, 12]);
      expect(scale.minorStep, 2);
      expect(scale.format(40), '40');
    });

    test('adds minor ticks before the first and after the last major', () {
      final ArcScale scale = ArcScale(
        const LvArcAxis(min: 3, max: 47, tickCount: 4, minorTickCount: 1),
      );
      expect(scale.ticks, <double>[10, 20, 30, 40]);
      expect(scale.minorTicks, <double>[5, 15, 25, 35, 45]);
    });

    test('can have no ticks or no minor ticks', () {
      final ArcScale none = ArcScale(const LvArcAxis(tickCount: 0));
      expect(none.ticks, isEmpty);
      expect(none.minorTicks, isEmpty);
      expect(none.minorStep, 100 / 5);
      final ArcScale major = ArcScale(const LvArcAxis(minorTickCount: 0));
      expect(major.minorTicks, isEmpty);
      expect(major.minorStep, 10);
    });

    test('drops the last tick of a full circle that lands on the first', () {
      expect(ArcScale(const LvArcAxis(sweepAngle: 360)).ticks, <double>[
        0,
        10,
        20,
        30,
        40,
        50,
        60,
        70,
        80,
        90,
      ]);
      expect(ArcScale(const LvArcAxis(sweepAngle: -360)).ticks, hasLength(10));
      // The maximum is not a tick here, so nothing overlaps.
      expect(
        ArcScale(const LvArcAxis(max: 95, sweepAngle: 360)).ticks.last,
        90,
      );
    });

    test('labels through the axis formatter', () {
      final ArcScale scale = ArcScale(
        const LvArcAxis(formatter: LvNumberFormatter(suffix: '%')),
      );
      expect(scale.format(50), '50%');
      expect(ArcScale(const LvArcAxis(max: 1)).format(0.5), '0.5');
    });
  });

  group('RadialFrame', () {
    test('bounds the arcs and a margin around the hub', () {
      final Rect full = RadialFrame.unitBounds(const <LvArcAxis>[LvArcAxis()]);
      expect(full.left, closeTo(-1, 1e-9));
      expect(full.top, closeTo(-1, 1e-9));
      expect(full.right, closeTo(1, 1e-9));
      expect(full.bottom, closeTo(math.sqrt1_2, 1e-9));

      const LvArcAxis top = LvArcAxis(startAngle: -90, sweepAngle: 180);
      final Rect half = RadialFrame.unitBounds(const <LvArcAxis>[top]);
      expect(half.left, closeTo(-1, 1e-9));
      expect(half.right, closeTo(1, 1e-9));
      expect(half.top, closeTo(-1, 1e-9));
      expect(half.bottom, RadialFrame.hubMargin);

      // Anticlockwise from 3 o'clock to 9 o'clock covers the same half.
      expect(
        RadialFrame.unitBounds(const <LvArcAxis>[
          LvArcAxis(startAngle: 90, sweepAngle: -180),
        ]),
        half,
      );

      // A quarter arc at a smaller radius stays clear of the hub margin.
      final Rect quarter = RadialFrame.unitBounds(const <LvArcAxis>[
        LvArcAxis(startAngle: 0, sweepAngle: 90, radius: 0.5),
      ]);
      expect(quarter.right, closeTo(0.5, 1e-9));
      expect(quarter.top, closeTo(-0.5, 1e-9));
      expect(quarter.left, -RadialFrame.hubMargin);
    });

    test('fits the arcs in a box, centred', () {
      final RadialFrame frame = RadialFrame.fit(
        const Size(300, 300),
        const <LvArcAxis>[LvArcAxis()],
        const <double>[0],
      );
      expect(frame.radius, 150);
      expect(frame.center.dx, 150);
      expect(
        frame.center.dy,
        closeTo((300 - 150 * (1 + math.sqrt1_2)) / 2 + 150, 1e-9),
      );
      _expectOffset(frame.point(90, 10), frame.center + const Offset(10, 0));

      final RadialFrame wide = RadialFrame.fit(
        const Size(400, 100),
        const <LvArcAxis>[LvArcAxis(startAngle: -90, sweepAngle: 180)],
        const <double>[0],
      );
      expect(wide.radius, closeTo(100 / 1.1, 1e-9));
      expect(wide.center.dx, 200);
    });

    test('shrinks to leave room for what reaches past an axis line', () {
      const List<LvArcAxis> axes = <LvArcAxis>[
        LvArcAxis(),
        LvArcAxis(radius: 0.5),
      ];
      expect(
        RadialFrame.fit(const Size(300, 300), axes, const <double>[
          10,
          0,
        ]).radius,
        140,
      );
      // The inner axis has room to spare until its pad passes 75.
      expect(
        RadialFrame.fit(const Size(300, 300), axes, const <double>[
          0,
          50,
        ]).radius,
        150,
      );
      expect(
        RadialFrame.fit(const Size(300, 300), axes, const <double>[
          0,
          100,
        ]).radius,
        100,
      );
      expect(
        RadialFrame.fit(const Size(300, 300), axes, const <double>[
          500,
          0,
        ]).radius,
        0,
      );
    });

    test('takes the shape of its arcs along unbounded directions', () {
      const List<LvArcAxis> half = <LvArcAxis>[
        LvArcAxis(startAngle: -90, sweepAngle: 180),
      ];
      expect(
        RadialFrame.sizeFor(
          const BoxConstraints(maxWidth: 300, maxHeight: 200),
          half,
        ),
        const Size(300, 200),
      );
      final Size column = RadialFrame.sizeFor(
        const BoxConstraints(maxWidth: 220),
        half,
      );
      expect(column.width, 220);
      expect(column.height, closeTo(220 * 1.1 / 2, 1e-9));
      final Size row = RadialFrame.sizeFor(
        const BoxConstraints(maxHeight: 110),
        half,
      );
      expect(row.width, closeTo(200, 1e-9));
      expect(row.height, 110);
      final Size free = RadialFrame.sizeFor(const BoxConstraints(), half);
      expect(free.width, RadialFrame.defaultWidth);
      expect(free.height, closeTo(RadialFrame.defaultWidth * 1.1 / 2, 1e-9));
      expect(
        RadialFrame.sizeFor(const BoxConstraints(minWidth: 500), half).width,
        500,
      );
    });
  });

  test('outerPads measures bands, bars and markers past the line', () {
    const List<LvArcAxis> axes = <LvArcAxis>[
      LvArcAxis(
        ranges: <LvRangeBand>[
          LvRangeBand(from: 0, to: 10),
          LvRangeBand(from: 10, to: 20, thickness: 10),
        ],
      ),
      LvArcAxis(radius: 0.5, lineWidth: 2),
      LvArcAxis(radius: 0.3, lineWidth: 4),
    ];
    expect(outerPads(axes, const <LvPointer>[], 6), <double>[2, 0, 0]);
    expect(
      outerPads(axes, const <LvPointer>[
        LvGaugeMarker(value: 1, axisIndex: 1, size: 12),
        LvGaugeBar(value: 1, thickness: 20, offset: -2),
        LvGaugeBar(value: 1, axisIndex: 2),
        LvGaugeNeedle(value: 1, axisIndex: 2, width: 50),
      ], 6),
      <double>[9, 5, 0],
    );
  });

  test('arcTickReach splits ticks between the line\'s sides', () {
    expect(arcTickReach(LvGaugeTickPosition.inside, 8), (8.0, 0.0));
    expect(arcTickReach(LvGaugeTickPosition.outside, 8), (0.0, 8.0));
    expect(arcTickReach(LvGaugeTickPosition.cross, 8), (4.0, 4.0));
  });

  test('outside labels and ticks reach past the line', () {
    const List<LvArcAxis> axes = <LvArcAxis>[
      LvArcAxis(),
      LvArcAxis(labelPosition: LvGaugeLabelPosition.outside, showLabels: false),
      LvArcAxis(
        startAngle: -90,
        sweepAngle: 180,
        max: 10,
        tickCount: 1,
        labelPosition: LvGaugeLabelPosition.outside,
      ),
      LvArcAxis(tickPosition: LvGaugeTickPosition.cross, showTicks: false),
      LvArcAxis(tickPosition: LvGaugeTickPosition.outside, tickCount: 0),
    ];
    final List<double> labels = measureOutsideLabels(
      axes,
      const TextStyle(fontSize: 10),
      TextScaler.noScaling,
      TextDirection.ltr,
    );
    // "0" at 9 o'clock and "10" at 3 o'clock: the wider is 20 across.
    expect(labels, <double>[0, 0, 20, 0, 0]);
    expect(tickPads(axes, const LvGaugeThemeData(), labels), <double>[
      0,
      0,
      // Its ticks are inside, so only the gap and the label.
      4 + 20,
      0,
      0,
    ]);
    expect(
      tickPads(
        const <LvArcAxis>[
          LvArcAxis(tickPosition: LvGaugeTickPosition.cross),
          LvArcAxis(tickPosition: LvGaugeTickPosition.outside),
        ],
        const LvGaugeThemeData(),
        const <double>[0, 0],
      ),
      <double>[4, 8],
    );
  });

  group('ArcDrag', () {
    // The default axis: from -135° clockwise to 135°, a gap at the bottom.
    ArcDrag drag(double at) => ArcDrag(-135, 270, at);

    test('follows the finger along the axis', () {
      final ArcDrag d = drag(0);
      expect(d.fraction, 0.5);
      d.update(90);
      expect(d.fraction, closeTo(225 / 270, 1e-12));
      // Moves take the shorter way round, so come back through the middle.
      d
        ..update(0)
        ..update(-135);
      expect(d.fraction, 0);
    });

    test('stays at an end until the finger comes back the same way', () {
      final ArcDrag d = drag(90)..update(135);
      expect(d.fraction, 1);
      // Through the gap and into the axis from its start: still the end.
      for (final double a in <double>[170, -170, -135, -100, 0]) {
        d.update(a);
        expect(d.fraction, 1, reason: 'at $a°');
      }
      // Back the way it went.
      for (final double a in <double>[-100, -170, 170]) {
        d.update(a);
        expect(d.fraction, 1, reason: 'back at $a°');
      }
      d.update(90);
      expect(d.fraction, closeTo(225 / 270, 1e-12));
    });

    test('stays at the start until the finger comes back', () {
      final ArcDrag d = drag(-90)
        ..update(-150)
        ..update(170)
        ..update(100);
      expect(d.fraction, 0);
      d
        ..update(170)
        ..update(-150)
        ..update(-90);
      expect(d.fraction, closeTo(45 / 270, 1e-12));
    });

    test('forgets whole turns past an end', () {
      final ArcDrag clockwise = drag(0);
      for (final double a in <double>[90, 180, -90, 0, 90, 180]) {
        clockwise.update(a);
      }
      expect(clockwise.fraction, 1);
      clockwise.update(90);
      expect(clockwise.fraction, closeTo(225 / 270, 1e-12));

      final ArcDrag anticlockwise = drag(0);
      for (final double a in <double>[-90, 180, 90, 0, -90, 180, 90]) {
        anticlockwise.update(a);
      }
      expect(anticlockwise.fraction, 0);
      anticlockwise
        ..update(180)
        ..update(-90);
      expect(anticlockwise.fraction, closeTo(45 / 270, 1e-12));
    });

    test('starts in the gap from the nearer end', () {
      expect(drag(150).fraction, 1);
      expect(drag(-150).fraction, 0);
    });

    test('does not wrap across the seam of a full circle', () {
      final ArcDrag d = ArcDrag(0, 360, 350);
      expect(d.fraction, closeTo(350 / 360, 1e-12));
      d.update(10);
      expect(d.fraction, 1);
      d.update(350);
      expect(d.fraction, closeTo(350 / 360, 1e-12));
    });

    test('runs the other way on an anticlockwise axis', () {
      final ArcDrag d = ArcDrag(90, -180, 0);
      expect(d.fraction, 0.5);
      d.update(-45);
      expect(d.fraction, 0.75);
    });
  });

  group('stepping', () {
    test('snapToStep clamps and snaps from the minimum', () {
      expect(snapToStep(42.3, 0, 100, null), 42.3);
      expect(snapToStep(142.3, 0, 100, null), 100);
      expect(snapToStep(42.3, 0, 100, 5), 40);
      expect(snapToStep(-5, 0, 100, 5), 0);
      expect(snapToStep(99, 0, 100, 7), 98);
      expect(snapToStep(1.3, 0.5, 2, 0.25), 1.25);
      expect(snapToStep(0.1 + 0.2, 0, 1, 0.1), 0.3);
    });

    test('stepFrom moves to the next step either way', () {
      expect(stepFrom(42.3, 1, 2, 0, 0, 100), 44);
      expect(stepFrom(42.3, -1, 2, 0, 0, 100), 42);
      expect(stepFrom(42, 1, 2, 0, 0, 100), 44);
      expect(stepFrom(42, -1, 2, 0, 0, 100), 40);
      expect(stepFrom(99, 1, 2, 0, 0, 100), 100);
      expect(stepFrom(0, -1, 2, 0, 0, 100), 0);
      expect(stepFrom(0.1 + 0.2, 1, 0.1, 0, 0, 1), 0.4);
      expect(stepFrom(1, 1, 3, 1, 1, 10), 4);
    });
  });
}
