/// Radial and linear gauges with axes, ranges, pointers and annotations, built
/// on Flutter's widgets layer.
///
/// - [LvRadialGauge]: one or more [LvArcAxis] axes along arcs, with
///   [LvRangeBand] bands, needle, marker and bar pointers ([LvGaugeNeedle],
///   [LvGaugeMarker], [LvGaugeBar]) and [LvRadialAnnotation] widgets.
/// - [LvLinearGauge]: one or more [LvLinearAxis] axes along straight lines,
///   across or up and down, with the same bands, marker and bar pointers,
///   and [LvLinearAnnotation] widgets.
///
/// Pointers animate to new values and can be dragged, with a finger, the
/// mouse, the keyboard or a screen reader. On both gauges the axes paint
/// once in a layer of their own, so a moving pointer repaints only the
/// pointer layer.
library;

import 'src/annotation.dart';
import 'src/axis.dart';
import 'src/linear_gauge.dart';
import 'src/pointer.dart';
import 'src/radial_gauge.dart';

export 'src/annotation.dart';
export 'src/axis.dart';
export 'src/linear_gauge.dart';
export 'src/pointer.dart';
export 'src/radial_gauge.dart';
