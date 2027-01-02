import 'package:flutter/widgets.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

// --8<-- [start:painter]
/// A two-tone compass needle. The canvas is turned for you: up, -y, is the
/// way the needle points.
void paintCompassNeedle(Canvas canvas, Size size, Color color) {
  const half = 11.0;
  final length = size.height;
  Path tip(double y) => Path()
    ..moveTo(-half, 0)
    ..lineTo(0, y)
    ..lineTo(half, 0)
    ..close();
  canvas
    ..drawPath(tip(-length), Paint()..color = const Color(0xFFD55E00))
    ..drawPath(tip(length), Paint()..color = const Color(0xFF9CA3AF));
}
// --8<-- [end:painter]

class CustomNeedleSample extends StatelessWidget {
  const CustomNeedleSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:gauge]
    return const LvRadialGauge(
      semanticLabel: 'Heading',
      axes: [
        LvArcAxis(
          max: 360,
          startAngle: 0, // north, at the top
          sweepAngle: 360,
          tickCount: 36,
          minorTickCount: 1,
          showLabels: false,
          lineWidth: 2,
        ),
      ],
      pointers: [
        LvGaugeNeedle(value: 42, length: 0.6, painter: paintCompassNeedle),
      ],
      annotations: [
        LvRadialAnnotation(angle: 0, radius: 0.78, child: _Point('N')),
        LvRadialAnnotation(angle: 90, radius: 0.78, child: _Point('E')),
        LvRadialAnnotation(angle: 180, radius: 0.78, child: _Point('S')),
        LvRadialAnnotation(angle: 270, radius: 0.78, child: _Point('W')),
      ],
    );
    // --8<-- [end:gauge]
  }
}

class _Point extends StatelessWidget {
  const _Point(this.letter);

  final String letter;

  @override
  Widget build(BuildContext context) => Text(
    letter,
    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
  );
}
