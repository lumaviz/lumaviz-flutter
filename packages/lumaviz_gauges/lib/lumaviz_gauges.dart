/// Radial and linear gauges with axes, ranges, pointers and annotations, built
/// on Flutter's widgets layer.
///
/// So far: [LvRadialGauge], with one or more [LvArcAxis] axes and their
/// [LvRangeBand] bands, needle, marker and bar pointers ([LvGaugeNeedle],
/// [LvGaugeMarker], [LvGaugeBar]) that animate and can be dragged, and
/// [LvRadialAnnotation] widgets. The axes paint once in a layer of their
/// own, so a moving pointer repaints only the pointer layer.
library;

import 'src/annotation.dart';
import 'src/axis.dart';
import 'src/pointer.dart';
import 'src/radial_gauge.dart';

export 'src/annotation.dart';
export 'src/axis.dart';
export 'src/pointer.dart';
export 'src/radial_gauge.dart';
