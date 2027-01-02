# lumaviz_gauges

Radial and linear gauges with axes, ranges, pointers and annotations, built on Flutter's widgets layer. A pointer animating to a new value repaints only the pointer layer: the axes are painted once, in a layer of their own, on both gauges.

Part of [Lumaviz](https://github.com/lumaviz/lumaviz-flutter): free under BSD-3-Clause, with no licence key, and built on Flutter's widgets layer.

```sh
flutter pub add lumaviz_gauges
```

**[Documentation](https://lumaviz.github.io/lumaviz-flutter/gauges/)** · **[Live gallery](https://lumaviz.github.io/lumaviz-flutter/demo/)** · **[Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/radial-gauge)** · **[Example](https://pub.dev/packages/lumaviz_gauges/example)**

[![A speedometer needle and a fuel bar animating to new values](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/clips/gauges.gif)](https://lumaviz.github.io/lumaviz-flutter/gauges/pointers/)

| [Radial gauge](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/) | [Linear gauge](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/) |
| :---: | :---: |
| [![A speedometer, a thermostat and a progress ring](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/radial-gauges.png)](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/) | [![A fuel gauge, a volume control and a vertical thermometer](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/linear-gauges.png)](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/) |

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

### Linear gauge

```dart
LvLinearGauge(
  semanticLabel: 'Battery',
  axes: const <LvLinearAxis>[
    LvLinearAxis(
      ranges: <LvRangeBand>[LvRangeBand(from: 0, to: 20)],
    ),
  ],
  pointers: <LvPointer>[
    LvGaugeBar(value: charge, thickness: 10),
    LvGaugeMarker(
      value: charge,
      shape: LvGaugeMarkerShape.triangle,
      offset: 14,
    ),
  ],
  annotations: <LvLinearAnnotation>[
    LvLinearAnnotation(
      value: charge,
      offset: -18,
      child: Text('${charge.round()} %'),
    ),
  ],
)
```

`orientation: Axis.vertical` stands it up. A horizontal axis runs from left to right, or from right to left in right-to-left text; a vertical one runs from bottom to top. `inverted: true` on an axis reverses either, such as a depth gauge that grows downwards.

The gauge is as long as its constraints allow (240 logical pixels when unbounded) and as thick as its axes, labels and pointers need, like a slider. In a thicker box the axes are centred. Annotations take no room of their own, so give the gauge room for any that sit away from the axes.

## Axes

### Arc axes

An `LvArcAxis` draws a line along its arc, with ticks and labels inside it by default.

- `min` and `max` set the range. `startAngle` and `sweepAngle` set the arc; a negative sweep runs anticlockwise, and 360 makes a full circle.
- Ticks fall on round values, as on a chart axis: about `tickCount` of them, with `minorTickCount` minor ticks between each pair. Labels that would overlap are thinned.
- `formatter:` takes any `LvFormatter<double>` from `lumaviz_core`, such as `LvNumberFormatter(suffix: ' %')`. It also formats the values screen readers announce.
- `radius` places the axis as a fraction of the gauge's radius. Give several axes different radii to nest them, such as km/h outside and mph inside.
- `ranges:` takes `LvRangeBand`s: coloured bands from one value to another. A band lies on the axis line and is as wide as it, unless given its own `thickness` and `offset`. Bands without a colour take the theme's green, orange and red in turn.
- `tickPosition` and `labelPosition` put ticks `inside` the arc (the default), `outside` it or `cross`ing it, and labels `inside` or `outside`, as on a linear axis. The gauge shrinks its arcs to fit whatever sits outside them.

### Linear axes

An `LvLinearAxis` takes the same `min`, `max`, `tickCount`, `minorTickCount`, `formatter`, colours, label style and `ranges`, plus:

- `tickPosition`: ticks `inside` the line (the default), `outside` it, or `cross`ing it.
- `labelPosition`: labels `inside` (the default) or `outside`.
- `inverted`: values grow the other way.

Inside is below a horizontal line and right of a vertical one, whatever the text direction; it is also where a positive `offset` on a band, pointer or annotation moves. Several axes stack across the gauge in order, `axisSpacing` (16) apart, all the same length, such as °C above the line and °F below it on a second axis. A hidden axis line keeps its room; set `lineWidth: 0` to drop it.

## Pointers

Pointers sit on an axis (`axisIndex`, 0 by default) and are drawn in order, above the axes. The linear gauge takes markers and bars; needles are for the radial gauge, and a linear gauge reports one as an error in debug builds and leaves it out in release builds.

| Pointer | Draws | Options |
| --- | --- | --- |
| `LvGaugeNeedle` | A needle from the centre, with a hub | `length` (a fraction of the axis radius), `width`, `tailLength`, `hubRadius` |
| `LvGaugeMarker` | A shape at the value, on the axis line | `shape` (circle, square, diamond, triangle), `size`, `offset` |
| `LvGaugeBar` | A bar along the axis line, from `origin` to the value | `origin` (the axis minimum by default), `thickness`, `offset`, `strokeCap` |

`painter:` replaces a needle or marker with your own drawing. The canvas is turned so that −y points outwards (at the axis line from a marker inside it) and +x the way values increase, so one painter works at any angle and on either gauge. On a linear gauge, outwards is up on a horizontal axis and left on a vertical one.

A bar's `painter:` (an `LvGaugeBarPainter`) gets the path along the middle of the bar, from its origin to its value (an arc on a radial gauge, a line on a linear one), with its thickness and colour, and draws in place of the built-in stroke: a gradient, dashes, segments.

```dart
LvGaugeBar(
  value: level,
  painter: (Canvas canvas, Path path, double thickness, Color color) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..color = color.withValues(alpha: 0.6),
    );
  },
)
```

A new `value` animates over `animationDuration` (500 ms) with `animationCurve`. `Duration.zero`, or the platform's reduce-motion setting, makes pointers jump. Values past the axis ends are drawn at the ends.

`double.nan` means there is no value, such as a sensor that is offline: the pointer isn't drawn, screen readers hear no value for it, and it can't be dragged until it has one. The keyboard moves a draggable one from the axis's minimum. Consider an annotation that says what is wrong, since the gauge only shows that nothing is there.

## Dragging

Pointers are fixed unless made draggable. The gauge reports the new value, already clamped to the axis and snapped to `step`, and the app passes it back, as with a slider:

```dart
LvGaugeMarker(
  value: target,
  draggable: true,
  step: 5,
  semanticLabel: 'Target',
  onChanged: (double value) => setState(() => target = value),
)
```

| Input | Does |
| --- | --- |
| Drag a needle anywhere along it, or a marker or bar end | Moves it to the finger, without animation. At an end it stays there until the finger comes back, so it never jumps across the gap |
| Arrow keys, with the pointer focused | One `step`, or one minor tick without a step. On a radial gauge, up and right increase, and left and right swap in right-to-left text. On a linear gauge, the arrows along the axis move the pointer the way they point; up increases across a horizontal axis, and right (left in right-to-left text) across a vertical one |
| Page Up and Page Down | One major tick |
| Home and End | The axis ends |
| Screen reader increase and decrease | The same as the arrow keys; each draggable pointer reads as a slider |

A touch grabs a pointer anywhere within the platform's minimum touch target around it (48 logical pixels on Android, 44 on iOS, 24 on desktop), however small it is drawn. A drag that starts on a pointer takes the gesture at once, so the pointer moves rather than a list it is in. Elsewhere, drags pass through to the gauge's parents and taps to its annotations. Dragging gives the pointer focus, and the mouse shows a grab cursor over it. A focused pointer gets a ring for keyboard users.

## Annotations

`LvRadialAnnotation` places a widget by `angle` and `radius` (a fraction of the gauge's radius, 0 at the centre), and `LvLinearAnnotation` by `value` on an axis (`axisIndex`) and `offset` from its line in logical pixels, each with its `alignment` point on that spot. Annotations paint above the axes and below the pointers. They are the gauge's only child widgets: ticks and labels are drawn, not built.

## Theme

Colours, line widths, tick sizes and the label style come from `LvGaugeThemeData`, under `LvTheme`'s `gauge`. An axis can override its own `lineColor`, `lineWidth` and `labelStyle`, and a pointer or band its `color`.

## Accessibility

The gauge reads as its `semanticLabel` ("Gauge" by default), with the values of its fixed pointers and the text of its annotations. Each draggable pointer is a slider of its own, with its value and the values that increase and decrease would give. Its node, and its keyboard focus, sit over the pointer in a square at least the platform's touch target, so exploring by touch finds each pointer where it is drawn. Labels follow the platform's text size, and the default theme's labels have at least 4.5:1 contrast on white.

Both gauges are tested against Flutter's tap target, labelled target and text contrast guidelines.

## Status

0.1.0 has the v1 gauge scope: the radial and linear gauges, each with several axes, range bands, needle, marker and bar pointers, animation, dragging and annotations.
