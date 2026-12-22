import 'dart:math' as math;
import 'dart:typed_data';

import 'package:lumaviz_core/lumaviz_core.dart';

/// A seeded random walk of [count] points, x being the index, held in typed
/// columns that the charts read in place.
LvXYColumns randomWalk(
  int count, {
  int seed = 1,
  double start = 50,
  double step = 1,
}) {
  final math.Random random = math.Random(seed);
  final Float64List xs = Float64List(count);
  final Float64List ys = Float64List(count);
  double y = start;
  for (int i = 0; i < count; i++) {
    y += (random.nextDouble() - 0.5) * step;
    xs[i] = i.toDouble();
    ys[i] = y;
  }
  return LvXYColumns(x: xs, y: ys);
}

/// A day's reading, as an app's own model might hold it.
class DailyReading {
  const DailyReading(this.day, this.value);

  final DateTime day;
  final double value;
}

/// A year of daily readings from [from], with a seasonal swing.
List<DailyReading> dailyReadings(DateTime from, {int days = 365}) {
  final math.Random random = math.Random(3);
  return <DailyReading>[
    for (int i = 0; i < days; i++)
      DailyReading(
        DateTime(from.year, from.month, from.day + i),
        14 +
            10 * math.sin((i - 100) / days * 2 * math.pi) +
            (random.nextDouble() - 0.5) * 4,
      ),
  ];
}

/// [count] points scattered around two clusters, in no particular order.
LvXYColumns clusters(int count) {
  final math.Random random = math.Random(5);
  final Float64List xs = Float64List(count);
  final Float64List ys = Float64List(count);
  double gauss() {
    // Box–Muller: two uniform values give one normally distributed value.
    final double u = 1 - random.nextDouble();
    final double v = random.nextDouble();
    return math.sqrt(-2 * math.log(u)) * math.cos(2 * math.pi * v);
  }

  for (int i = 0; i < count; i++) {
    final bool first = random.nextBool();
    xs[i] = (first ? 30 : 65) + gauss() * (first ? 8 : 12);
    ys[i] = (first ? 40 : 70) + gauss() * (first ? 10 : 6);
  }
  return LvXYColumns(x: xs, y: ys, sortedByX: false);
}
