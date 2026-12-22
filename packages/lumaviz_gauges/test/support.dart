import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_gauges/src/render_face.dart';
import 'package:lumaviz_gauges/src/render_pointers.dart';

/// [child] centred in a [width] × [height] box.
Widget host(
  Widget child, {
  double width = 300,
  double height = 300,
  TextDirection textDirection = TextDirection.ltr,
}) => Directionality(
  textDirection: textDirection,
  child: Center(
    child: SizedBox(width: width, height: height, child: child),
  ),
);

/// The gauge's face.
RenderGaugeFace faceOf(WidgetTester tester) =>
    tester.renderObject<RenderGaugeFace>(find.byType(GaugeFace));

/// The gauge's pointer layer.
RenderGaugePointers pointersOf(WidgetTester tester) =>
    tester.renderObject<RenderGaugePointers>(find.byType(GaugePointers));

/// The global position [distance] logical pixels from the gauge's centre
/// towards [degrees].
Offset gaugePoint(WidgetTester tester, double degrees, double distance) {
  final RenderGaugeFace face = faceOf(tester);
  return face.localToGlobal(face.frame.point(degrees, distance));
}

/// The gauge's radius, in logical pixels.
double gaugeRadius(WidgetTester tester) => faceOf(tester).frame.radius;

/// Holds values for a gauge that the gauge reports changes to, as an app
/// would.
class Harness extends StatefulWidget {
  /// Creates a harness starting at [values].
  const Harness({super.key, required this.values, required this.builder});

  /// The starting values.
  final List<double> values;

  /// Builds the gauge from the current values and a setter for value `i`.
  final Widget Function(
    List<double> values,
    void Function(int i, double value) set,
  )
  builder;

  @override
  State<Harness> createState() => HarnessState();
}

/// The state of a [Harness], for tests to read and set values.
class HarnessState extends State<Harness> {
  /// The current values.
  late final List<double> values = <double>[...widget.values];

  /// Every value reported, in order.
  final List<(int, double)> reported = <(int, double)>[];

  /// Sets value [i], as the gauge's callback does.
  void set(int i, double value) {
    reported.add((i, value));
    setState(() => values[i] = value);
  }

  @override
  Widget build(BuildContext context) => widget.builder(values, set);
}
