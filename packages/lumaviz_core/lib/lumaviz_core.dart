/// Shared engine for Lumaviz: scales, data sources, theme tokens and behaviours
/// used by the chart, grid and gauge packages.
///
/// So far: scales with "nice" ticks, the x/y data forms that chart series
/// read in place, live series kept by an `LvSeriesController`, LTTB
/// downsampling (`LvLttb`), value formatters and theme tokens. Scales, data
/// and formatters work without a widget tree and in isolates; only the
/// series controller needs a Flutter binding, to time its notifications.
library;

export 'src/data/xy_data.dart';
export 'src/format/formatter.dart';
export 'src/scales/category_scale.dart';
export 'src/scales/linear_scale.dart';
export 'src/scales/log_scale.dart';
export 'src/scales/scale.dart';
export 'src/scales/ticks.dart';
export 'src/scales/time_scale.dart';
export 'src/theme/theme.dart';
