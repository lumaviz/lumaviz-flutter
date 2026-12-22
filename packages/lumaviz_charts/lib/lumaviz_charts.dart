/// Cartesian charts for large datasets, built on Flutter's widgets layer.
///
/// So far: [LvCartesianChart] with [LvLineSeries] and [LvNumericAxis]. Series
/// read their points in place through `lumaviz_core`'s x/y data, and draw a
/// million points about as fast as a thousand.
library;

import 'src/axis.dart';
import 'src/cartesian_chart.dart';
import 'src/series.dart';

export 'src/axis.dart';
export 'src/cartesian_chart.dart';
export 'src/render_cartesian_chart.dart';
export 'src/series.dart';
