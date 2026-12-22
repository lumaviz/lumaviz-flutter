import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

/// Expects [same] to equal [base], with the same hash, and every one of
/// [different] to differ from it.
void _expectValueEquality(Object base, Object same, List<Object> different) {
  expect(same, base);
  expect(same.hashCode, base.hashCode);
  for (final Object other in different) {
    expect(other, isNot(base));
  }
}

void _painter(Canvas canvas, Size size, Color color) {}

void _onChanged(double value) {}

void main() {
  test('LvRangeBand has value equality', () {
    _expectValueEquality(
      const LvRangeBand(from: 0, to: 10),
      const LvRangeBand(from: 0, to: 10),
      const <Object>[
        LvRangeBand(from: 1, to: 10),
        LvRangeBand(from: 0, to: 11),
        LvRangeBand(from: 0, to: 10, color: Color(0xFF000000)),
        LvRangeBand(from: 0, to: 10, thickness: 3),
        LvRangeBand(from: 0, to: 10, offset: 3),
      ],
    );
  });

  test('LvArcAxis has value equality', () {
    _expectValueEquality(
      const LvArcAxis(ranges: <LvRangeBand>[LvRangeBand(from: 0, to: 1)]),
      LvArcAxis(ranges: <LvRangeBand>[LvRangeBand(from: 0, to: 1)]),
      const <Object>[
        LvArcAxis(min: -1),
        LvArcAxis(max: 50),
        LvArcAxis(startAngle: 0),
        LvArcAxis(sweepAngle: 90),
        LvArcAxis(radius: 0.5),
        LvArcAxis(tickCount: 4),
        LvArcAxis(minorTickCount: 1),
        LvArcAxis(formatter: LvNumberFormatter(decimals: 1)),
        LvArcAxis(showAxisLine: false),
        LvArcAxis(showTicks: false),
        LvArcAxis(showLabels: false),
        LvArcAxis(lineColor: Color(0xFF000000)),
        LvArcAxis(lineWidth: 1),
        LvArcAxis(labelStyle: TextStyle(fontSize: 20)),
        LvArcAxis(),
      ],
    );
  });

  test('LvArcAxis checks its arguments', () {
    expect(() => LvArcAxis(min: 1, max: 1), throwsAssertionError);
    expect(() => LvArcAxis(sweepAngle: 0), throwsAssertionError);
    expect(() => LvArcAxis(sweepAngle: 361), throwsAssertionError);
    expect(() => LvArcAxis(sweepAngle: -361), throwsAssertionError);
    expect(() => LvArcAxis(radius: 0), throwsAssertionError);
    expect(() => LvArcAxis(tickCount: -1), throwsAssertionError);
    expect(() => LvArcAxis(minorTickCount: -1), throwsAssertionError);
  });

  test('pointers have value equality', () {
    _expectValueEquality(
      const LvGaugeNeedle(value: 1),
      const LvGaugeNeedle(value: 1),
      const <Object>[
        LvGaugeNeedle(value: 2),
        LvGaugeNeedle(value: 1, axisIndex: 1),
        LvGaugeNeedle(value: 1, color: Color(0xFF000000)),
        LvGaugeNeedle(value: 1, draggable: true),
        LvGaugeNeedle(value: 1, step: 1),
        LvGaugeNeedle(value: 1, onValueChanged: _onChanged),
        LvGaugeNeedle(value: 1, semanticLabel: 'Speed'),
        LvGaugeNeedle(value: 1, length: 0.5),
        LvGaugeNeedle(value: 1, width: 2),
        LvGaugeNeedle(value: 1, tailLength: 0.1),
        LvGaugeNeedle(value: 1, hubRadius: 2),
        LvGaugeNeedle(value: 1, painter: _painter),
        LvGaugeMarker(value: 1),
      ],
    );
    _expectValueEquality(
      const LvGaugeMarker(value: 1),
      const LvGaugeMarker(value: 1),
      const <Object>[
        LvGaugeMarker(value: 2),
        LvGaugeMarker(value: 1, shape: LvGaugeMarkerShape.square),
        LvGaugeMarker(value: 1, size: 3),
        LvGaugeMarker(value: 1, offset: 3),
        LvGaugeMarker(value: 1, painter: _painter),
        LvGaugeBar(value: 1),
      ],
    );
    _expectValueEquality(
      const LvGaugeBar(value: 1),
      const LvGaugeBar(value: 1),
      const <Object>[
        LvGaugeBar(value: 2),
        LvGaugeBar(value: 1, origin: 0),
        LvGaugeBar(value: 1, thickness: 3),
        LvGaugeBar(value: 1, offset: 3),
        LvGaugeBar(value: 1, strokeCap: StrokeCap.round),
        LvGaugeNeedle(value: 1),
      ],
    );
  });

  test('pointers check their arguments', () {
    expect(() => LvGaugeBar(value: 0, axisIndex: -1), throwsAssertionError);
    expect(() => LvGaugeBar(value: 0, step: 0), throwsAssertionError);
    expect(() => LvGaugeNeedle(value: 0, length: 0), throwsAssertionError);
    expect(() => LvGaugeNeedle(value: 0, width: -1), throwsAssertionError);
    expect(() => LvGaugeNeedle(value: 0, tailLength: -1), throwsAssertionError);
    expect(() => LvGaugeNeedle(value: 0, hubRadius: -1), throwsAssertionError);
    expect(() => LvGaugeMarker(value: 0, size: 0), throwsAssertionError);
  });

  test('LvRadialAnnotation has value equality', () {
    const Widget child = SizedBox();
    _expectValueEquality(
      const LvRadialAnnotation(child: child),
      const LvRadialAnnotation(child: child),
      const <Object>[
        LvRadialAnnotation(child: SizedBox(width: 1)),
        LvRadialAnnotation(child: child, angle: 1),
        LvRadialAnnotation(child: child, radius: 1),
        LvRadialAnnotation(child: child, alignment: Alignment.topLeft),
      ],
    );
  });
}
