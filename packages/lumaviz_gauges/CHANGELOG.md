## Unreleased

- **A pointer whose value is NaN shows no value.** In release builds it pointed at the axis's maximum, and screen readers announced the maximum; debug builds threw. Now it isn't drawn or announced until it has a value.
- An infinite value goes to the axis's end in debug builds too, where it threw.
- Docs: nine gauges to copy from, each running in its page, and every option listed. The README shows what there is and how to start; the long reference moved to the documentation. The main classes show a picture and an example in the API reference.

## 0.1.2

- Docs: the README links to the live playground, where every option can be tried and its code copied.

## 0.1.1

- Docs: screenshots on pub.dev, and images and clips in the README that link to their pages in the documentation.
- Links to the documentation site and its live gallery, and a description that says what the package is for.

## 0.1.0

First release.

- `LvRadialGauge`: a round gauge that fits its arcs to its box. The axes paint once in a layer of their own and the pointers in another, so a moving pointer repaints only the pointer layer. It follows `LvTheme` and the platform text size, and describes itself to screen readers.
- `LvArcAxis`: an axis along an arc, with round ticks from `lumaviz_core`, minor ticks, labels through any `LvFormatter`, and its own radius, so several axes can nest. Labels that would overlap are thinned.
- `LvRangeBand`: coloured bands along an axis.
- Pointers: `LvGaugeNeedle`, `LvGaugeMarker` (circle, square, diamond or triangle) and `LvGaugeBar` (a progress arc from the axis start or any origin). `painter` replaces a needle or marker. New values animate, with a duration and curve, and jump under reduced motion.
- Dragging: a `draggable` pointer follows a finger or the mouse, the arrow, page, Home and End keys, and screen reader increase and decrease, reporting values clamped to the axis and snapped to `step` through `onChanged`. Each draggable pointer reads as a slider.
- `LvRadialAnnotation`: widgets placed by angle and radius.
- `LvLinearGauge`: a straight gauge, horizontal or vertical, that runs right to left in right-to-left text. It fills its length, takes the thickness its axes need, and stacks several axes side by side. Like the radial gauge, it paints its axes and its pointers in separate layers, follows `LvTheme` and the text size, and describes itself to screen readers.
- `LvLinearAxis`: a straight axis with the arc axis's ticks, labels, formatter, colours and range bands, plus `inverted`, `tickPosition` (`LvGaugeTickPosition`: inside, outside or across the line) and `labelPosition` (`LvGaugeLabelPosition`: inside or outside).
- The linear gauge takes `LvGaugeMarker` and `LvGaugeBar` pointers, which animate and drag as on the radial gauge, with arrow keys that follow the way the axis runs. `LvGaugeNeedle` stays radial: a linear gauge reports one as an error in debug builds and leaves it out in release builds.
- `LvLinearAnnotation`: widgets placed by value along an axis and offset from its line.
- `LvArcAxis` takes `tickPosition` and `labelPosition` too: ticks inside, outside or across the arc, and labels inside or outside it. The gauge shrinks its arcs to make room.
- `LvGaugeBar.painter` (`LvGaugeBarPainter`): draws a bar along its path, an arc or a line, in place of the built-in stroke.
- A draggable pointer is grabbed within the platform's minimum touch target (48 on Android, 44 on iOS, 24 on desktop) however small it is drawn, and its slider node and focus sit over it in a square at least that size, rather than over the whole gauge.
