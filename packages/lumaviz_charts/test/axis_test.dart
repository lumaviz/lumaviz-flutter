import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  group('LvNumericAxis.resolveRange', () {
    test('fits the data and widens to round ticks', () {
      expect(const LvNumericAxis().resolveRange(3, 97), (0.0, 100.0));
      expect(const LvNumericAxis().resolveRange(-0.12, 0.93), (-0.2, 1.0));
    });

    test('never moves ends that are given', () {
      expect(const LvNumericAxis(min: 0).resolveRange(3, 97), (0.0, 100.0));
      expect(const LvNumericAxis(min: 5).resolveRange(3, 97), (5.0, 100.0));
      expect(const LvNumericAxis(min: 5, max: 95).resolveRange(3, 97), (
        5.0,
        95.0,
      ));
    });

    test('can follow the data exactly', () {
      expect(const LvNumericAxis(nice: false).resolveRange(3, 97), (3.0, 97.0));
    });

    test('gives an empty span some length', () {
      expect(const LvNumericAxis().resolveRange(5, 5), (4.0, 6.0));
      expect(const LvNumericAxis().resolveRange(null, null), (0.0, 1.0));
      expect(const LvNumericAxis(min: 2, max: 2).resolveRange(null, null), (
        2.0,
        3.0,
      ));
      expect(const LvNumericAxis(min: 2, nice: false).resolveRange(2, 2), (
        2.0,
        3.0,
      ));
    });

    test('still rounds when ticks are hidden', () {
      expect(const LvNumericAxis(tickCount: 0).resolveRange(3, 97), (
        0.0,
        100.0,
      ));
    });
  });

  test('LvNumericAxis has value equality', () {
    expect(const LvNumericAxis(min: 1), const LvNumericAxis(min: 1));
    expect(
      const LvNumericAxis(min: 1).hashCode,
      const LvNumericAxis(min: 1).hashCode,
    );
    expect(const LvNumericAxis(), isNot(const LvNumericAxis(nice: false)));
  });

  test('LvLineSeries compares its data by identity', () {
    final LvXYColumns data = LvXYColumns(
      x: Float64List.fromList(<double>[0, 1]),
      y: Float64List.fromList(<double>[0, 1]),
    );
    final LvXYColumns same = LvXYColumns(x: data.x, y: data.y);
    expect(LvLineSeries(data: data), LvLineSeries(data: data));
    expect(
      LvLineSeries(data: data).hashCode,
      LvLineSeries(data: data).hashCode,
    );
    expect(LvLineSeries(data: data), isNot(LvLineSeries(data: same)));
    expect(
      LvLineSeries(data: data, color: const Color(0xFF000000)),
      isNot(LvLineSeries(data: data)),
    );
  });
}
