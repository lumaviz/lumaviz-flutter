import 'package:flutter/widgets.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

class GaugeSliderSample extends StatefulWidget {
  const GaugeSliderSample({super.key});

  @override
  State<GaugeSliderSample> createState() => _GaugeSliderSampleState();
}

class _GaugeSliderSampleState extends State<GaugeSliderSample> {
  double _from = 25;
  double _to = 70;

  @override
  Widget build(BuildContext context) => Center(
    // --8<-- [start:gauge]
    child: LvLinearGauge(
      semanticLabel: 'Price range',
      axes: const [LvLinearAxis(tickCount: 5, minorTickCount: 1)],
      pointers: [
        // The bar runs between the two handles.
        LvGaugeBar(origin: _from, value: _to),
        LvGaugeMarker(
          value: _from,
          size: 24,
          draggable: true,
          step: 1,
          semanticLabel: 'From',
          onChanged: (value) =>
              setState(() => _from = value > _to ? _to : value),
        ),
        LvGaugeMarker(
          value: _to,
          size: 24,
          draggable: true,
          step: 1,
          semanticLabel: 'To',
          onChanged: (value) =>
              setState(() => _to = value < _from ? _from : value),
        ),
      ],
      annotations: [
        LvLinearAnnotation(
          value: (_from + _to) / 2,
          offset: -30,
          child: Text('\$${_from.round()} to \$${_to.round()}'),
        ),
      ],
    ),
    // --8<-- [end:gauge]
  );
}
