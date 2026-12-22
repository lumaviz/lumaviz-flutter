/// Cartesian charts for large datasets, built on Flutter's widgets layer.
///
/// So far: [LvCartesianChart] with line, step, area, bar and scatter series
/// such as [LvLineSeries], numeric, log, time and category axes such as
/// [LvNumericAxis], zooming and panning with [LvZoomBehavior],
/// [LvPanBehavior] and [LvChartController], reading values with
/// [LvTrackballBehavior] and [LvTooltipBehavior], an [LvLegend], and live
/// charts that follow `lumaviz_core`'s `LvSeriesController` with
/// [LvFollowBehavior]. Series read their points in place through
/// `lumaviz_core`'s x/y data, and draw a million points about as fast as a
/// thousand.
///
/// An [LvSeriesRenderer] draws any series its own way, and an
/// [LvCustomSeries] is a series only its renderer draws. The renderer gets
/// an [LvSeriesPaintContext] with the visible ranges, a projection to
/// pixels, the visible points and the built-ins' per-pixel decimation.
///
/// [LvSparkline] is a small chart with no axes, for table cells, KPI tiles
/// and inline text.
library;

import 'src/axis.dart';
import 'src/cartesian_chart.dart';
import 'src/interaction.dart';
import 'src/legend.dart';
import 'src/render_cartesian_chart.dart';
import 'src/series.dart';
import 'src/sparkline.dart';

export 'src/axis.dart';
export 'src/cartesian_chart.dart';
export 'src/interaction.dart';
export 'src/legend.dart';
export 'src/render_cartesian_chart.dart';
export 'src/render_sparkline.dart';
export 'src/series.dart';
export 'src/sparkline.dart';
