# lumaviz_gauges

Radial and linear gauges with axes, ranges, pointers and annotations, built on Flutter's widgets layer. A pointer animating to a new value repaints only the pointer layer: the axes are painted once, in a layer of their own.

Part of [Lumaviz](https://github.com/lumaviz/lumaviz-flutter). **Not released yet**: see the [plan](https://github.com/lumaviz/lumaviz-flutter/blob/main/docs/plan.md).

## Usage

```dart
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

SizedBox(
  width: 240,
  height: 240,
  child: LvRadialGauge(
    semanticLabel: 'Speed',
    axes: const <LvArcAxis>[
      LvArcAxis(
        max: 200,
        ranges: <LvRangeBand>[
          LvRangeBand(from: 0, to: 120),
          LvRangeBand(from: 120, to: 160),
          LvRangeBand(from: 160, to: 200),
        ],
      ),
    ],
    pointers: <LvPointer>[
      LvGaugeBar(value: speed),
      LvGaugeNeedle(value: speed),
    ],
    annotations: <LvRadialAnnotation>[
      LvRadialAnnotation(
        angle: 180,
        radius: 0.45,
        child: Text('${speed.round()} km/h'),
      ),
    ],
  ),
)
```

Angles are in degrees, clockwise from 12 o'clock. The default axis runs from 0 to 100 over 270°, from -135° to 135°, leaving a gap at the bottom. A half circle is `LvArcAxis(startAngle: -90, sweepAngle: 180)`.

The gauge fills its box and centres its arcs in it. Where a direction is unbounded, such as the height in a column, it takes the shape of its arcs: a half circle is about twice as wide as it is tall.

## Axes

An `LvArcAxis` draws a line along its arc, with ticks and labels inside it.

- `min` and `max` set the range. `startAngle` and `sweepAngle` set the arc; a negative sweep runs anticlockwise, and 360 makes a full circle.
- Ticks fall on round values, as on a chart axis: about `tickCount` of them, with `minorTickCount` minor ticks between each pair. Labels that would overlap are thinned.
- `formatter:` takes any `LvFormatter<double>` from `lumaviz_core`, such as `LvNumberFormatter(suffix: ' %')`. It also formats the values screen readers announce.
- `radius` places the axis as a fraction of the gauge's radius. Give several axes different radii to nest them, such as km/h outside and mph inside.
- `ranges:` takes `LvRangeBand`s: coloured bands from one value to another. A band lies on the axis line and is as wide as it, unless given its own `thickness` and `offset`. Bands without a colour take the theme's green, orange and red in turn.

## Pointers

Pointers sit on an axis (`axisIndex`, 0 by default) and are drawn in order, above the axes.

| Pointer | Draws | Options |
| --- | --- | --- |
| `LvGaugeNeedle` | A needle from the centre, with a hub | `length` (a fraction of the axis radius), `width`, `tailLength`, `hubRadius` |
| `LvGaugeMarker` | A shape at the value, on the axis line | `shape` (circle, square, diamond, triangle), `size`, `offset` |
| `LvGaugeBar` | A bar along the axis line, from `origin` to the value | `origin` (the axis minimum by default), `thickness`, `offset`, `strokeCap` |

`painter:` replaces a needle or marker with your own drawing. The canvas is turned so that −y points at the axis line and +x the way values increase, so one painter works at any angle.

A new `value` animates over `animationDuration` (500 ms) with `animationCurve`. `Duration.zero`, or the platform's reduce-motion setting, makes pointers jump. Values past the axis ends are drawn at the ends.

## Dragging

Pointers are fixed unless made draggable. The gauge reports the new value, already clamped to the axis and snapped to `step`, and the app passes it back, as with a slider:

```dart
LvGaugeMarker(
  value: target,
  draggable: true,
  step: 5,
  semanticLabel: 'Target',
  onValueChanged: (double value) => setState(() => target = value),
)
```

| Input | Does |
| --- | --- |
| Drag a needle anywhere along it, or a marker or bar end | Moves it to the finger, without animation. At an end it stays there until the finger comes back, so it never jumps across the gap |
| Arrow keys, with the pointer focused | One `step`, or one minor tick without a step. Left and right swap in right-to-left text |
| Page Up and Page Down | One major tick |
| Home and End | The axis ends |
| Screen reader increase and decrease | The same as the arrow keys; each draggable pointer reads as a slider |

A drag that starts on a pointer takes the gesture at once, so the pointer moves rather than a list it is in. Elsewhere, drags pass through to the gauge's parents and taps to its annotations. Dragging gives the pointer focus, and the mouse shows a grab cursor over it. A focused pointer gets a ring for keyboard users.

## Annotations

`LvRadialAnnotation` places a widget by `angle` and `radius` (a fraction of the gauge's radius, 0 at the centre), with its `alignment` point on that spot. Annotations paint above the axes and below the pointers. They are the gauge's only child widgets: ticks and labels are drawn, not built.

## Theme

Colours, line widths, tick sizes and the label style come from `LvGaugeThemeData`, under `LvTheme`'s `gauge`. An axis can override its own `lineColor`, `lineWidth` and `labelStyle`, and a pointer or band its `color`.

## Accessibility

The gauge reads as its `semanticLabel` ("Gauge" by default), with the values of its fixed pointers. Each draggable pointer is a slider of its own, with its value and the values that increase and decrease would give. Labels follow the platform's text size.

## Status

So far: the radial gauge, with several axes, range bands, needle, marker and bar pointers, animation, dragging and annotations. The linear gauge comes next, reusing the bands and the marker and bar pointers, before 0.1.0.
