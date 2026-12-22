## 0.1.0-dev.1

- `LvRadialGauge`: a round gauge that fits its arcs to its box. The axes paint once in a layer of their own and the pointers in another, so a moving pointer repaints only the pointer layer. It follows `LvTheme` and the platform text size, and describes itself to screen readers.
- `LvArcAxis`: an axis along an arc, with round ticks from `lumaviz_core`, minor ticks, labels through any `LvFormatter`, and its own radius, so several axes can nest. Labels that would overlap are thinned.
- `LvRangeBand`: coloured bands along an axis.
- Pointers: `LvGaugeNeedle`, `LvGaugeMarker` (circle, square, diamond or triangle) and `LvGaugeBar` (a progress arc from the axis start or any origin). `painter` replaces a needle or marker. New values animate, with a duration and curve, and jump under reduced motion.
- Dragging: a `draggable` pointer follows a finger or the mouse, the arrow, page, Home and End keys, and screen reader increase and decrease, reporting values clamped to the axis and snapped to `step` through `onValueChanged`. Each draggable pointer reads as a slider.
- `LvRadialAnnotation`: widgets placed by angle and radius.
