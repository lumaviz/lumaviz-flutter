/// Shared engine for Lumaviz: scales, data sources, theme tokens and behaviours
/// used by the chart, grid and gauge packages.
///
/// So far: scales that map data onto positions, with "nice" ticks. They are
/// pure Dart, so they work without a widget tree and in isolates.
library;

export 'src/scales/category_scale.dart';
export 'src/scales/linear_scale.dart';
export 'src/scales/log_scale.dart';
export 'src/scales/scale.dart';
export 'src/scales/ticks.dart';
export 'src/scales/time_scale.dart';
