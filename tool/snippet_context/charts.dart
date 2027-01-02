// What the snippets about charts and data take from the reader's app.
// ignore_for_file: depend_on_referenced_packages, public_member_api_docs
import 'dart:typed_data';

import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

class Reading {
  const Reading(
    this.day,
    this.time,
    this.seconds,
    this.value,
    this.count,
    this.celsius,
  );
  final DateTime day;
  final DateTime time;
  final double seconds;
  final double value;
  final double count;
  final double? celsius;
}

class DashedRenderer extends LvSeriesRenderer {
  const DashedRenderer();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class GradientAreaRenderer extends LvSeriesRenderer {
  const GradientAreaRenderer();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

late LvChartController controller;
late List<LvCartesianSeries> series;
late List<Reading> readings;
late List<double> unitsSold;

late LvXYData data;
late LvXYData orders;
late LvXYData trend;
late LvXYData growth;
late LvXYData quarters;
late LvXYData capacity;
late LvXYData demand;
late LvXYData targets;
late LvXYData revenue;
late LvXYData balance;
late LvXYData load;

late Float64List xs;
late Float64List ys;
late Float64List times;
late Float64List values;
late Float64List heights;
late Float64List weights;
late double t;
late double seconds;
late double value;
