/// Cartesian charts for large datasets, built on Flutter's widgets layer.
///
/// So far: [LvCartesianChart] with line, step, area, bar and scatter series
/// such as [LvLineSeries], numeric, log, time and category axes such as
/// [LvNumericAxis], zooming and panning with [LvZoomBehavior],
/// [LvPanBehavior] and [LvChartController], reading values with
/// [LvTrackballBehavior] and [LvTooltipBehavior], and an [LvLegend]. Series read their points
/// in place through `lumaviz_core`'s x/y data, and draw a million points
/// about as fast as a thousand.
library;

import 'src/axis.dart';
import 'src/cartesian_chart.dart';
import 'src/interaction.dart';
import 'src/legend.dart';
import 'src/series.dart';

export 'src/axis.dart';
export 'src/cartesian_chart.dart';
export 'src/interaction.dart';
export 'src/legend.dart';
export 'src/render_cartesian_chart.dart';
export 'src/series.dart';
