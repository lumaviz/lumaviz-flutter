---
title: Flutter gauge pointers and dragging
description: Needles, markers and bars on Flutter gauges with Lumaviz. Animated values, draggable pointers that work like sliders, keyboard and screen reader input, and custom pointer painters.
image: images/radial-gauges.png
---

# Pointers and dragging

| Pointer | Draws | Options |
| --- | --- | --- |
| `LvGaugeNeedle` | A needle from the centre, with a hub (radial gauge only) | `length`, `width`, `tailLength`, `hubRadius` |
| `LvGaugeMarker` | A shape at the value, on the axis line | `shape` (circle, square, diamond, triangle), `size`, `offset` |
| `LvGaugeBar` | A bar along the axis line, from `origin` to the value | `origin`, `thickness`, `offset`, `strokeCap` |

Pointers sit on an axis (`axisIndex`, 0 by default) and are drawn in order, above the axes.

## Animation

A new `value` animates over the gauge's `animationDuration` (500 ms) with its `animationCurve`. `Duration.zero`, or the platform's reduce-motion setting, makes pointers jump. Values past the axis ends are drawn at the ends.

`double.nan` means there is no value, such as a sensor that is offline: the pointer isn't drawn, screen readers hear no value for it, and it can't be dragged until it has one. The keyboard moves a draggable one from the axis's minimum. Consider an annotation that says what is wrong, since the gauge only shows that nothing is there.

Only the pointer layer repaints while a pointer moves; the axes, ticks and labels stay as they were painted.

## Dragging

Pointers are fixed unless made draggable. The gauge reports the new value, already clamped to the axis and snapped to `step`, and your app passes it back, as with a `Slider`:

[[sample gauges/thermostat:gauge]]

| Input | Does |
| --- | --- |
| Drag a needle, a marker or a bar's end | Moves it to the finger, without animation |
| Arrow keys, with the pointer focused | One `step`, or one minor tick without a step |
| Page Up and Page Down | One major tick |
| Home and End | The axis ends |
| Screen reader increase and decrease | The same as the arrow keys; each draggable pointer reads as a slider |

A touch grabs a pointer anywhere within the platform's minimum touch target around it (48 logical pixels on Android, 44 on iOS, 24 on desktop), however small it's drawn. A drag that starts on a pointer moves it rather than a list it's in; elsewhere, drags pass through. At an end of a dial the pointer stays until the finger comes back, so it never jumps across the gap.

On a dial, up and right increase the value, and left and right swap in right-to-left text. On a linear gauge, the arrows move the pointer the way they point.

## Custom painters

`painter:` replaces a needle or marker with your own drawing. The canvas is turned so that −y points outwards and +x the way values increase, so one painter works at any angle and on either gauge.

[[sample gauges/custom_needle:painter]]

A bar's `painter:` gets the path along the middle of the bar, its thickness and its colour, and draws in place of the built-in stroke: a gradient, dashes, segments.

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

## Annotations

`LvRadialAnnotation` places a widget by `angle` and `radius` (a fraction of the gauge's radius, 0 at the centre). `LvLinearAnnotation` places one by `value` on an axis and `offset` from its line. Annotations paint above the axes and below the pointers.

## Options

### LvGaugeNeedle

Radial gauges only.

[[options LvGaugeNeedle]]

### LvGaugeMarker

[[options LvGaugeMarker]]

### LvGaugeBar

[[options LvGaugeBar]]

### LvRadialAnnotation

[[options LvRadialAnnotation]]

### LvLinearAnnotation

[[options LvLinearAnnotation]]
