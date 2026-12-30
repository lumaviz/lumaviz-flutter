---
title: Accessible Flutter charts, data grid and gauges
description: Accessible Flutter charts, data grid and gauges with Lumaviz. Keyboard control, screen readers, platform touch targets, text scaling, right-to-left text, reduced motion and contrast-checked colours.
---

# Accessibility

Lumaviz components are built to be used without a mouse, without sight of the screen, and at any text size.

## Keyboard

| Component | Keys |
| --- | --- |
| Charts with zoom, pan, a trackball or a tooltip | Tab to focus; + and - zoom; arrows pan; Left and Right step through points; Escape hides; Home resets. See [Zoom and pan](charts/zoom-and-pan.md#keyboard) |
| Legend items | Tab to focus; Enter or Space hides or shows the series |
| Data grid | Tab to focus; arrows move from cell to cell; Space selects; Enter or F2 edits; Up from the first row reaches the headers. See [Selection and keyboard](grid/selection-and-keyboard.md#keyboard) |
| Draggable gauge pointers | Arrows step; Page Up and Page Down jump a major tick; Home and End go to the ends. See [Pointers](gauges/pointers.md#dragging) |

Focused charts, legend items, grid cells and pointers show a focus ring.

## Screen readers

- A chart reads as its `semanticLabel`. Zoom and pan are available as screen reader actions, and each point stepped to with the keyboard is announced.
- Legend items read as toggle buttons.
- A gauge reads as its `semanticLabel` with its pointers' values and its annotations' text. Each draggable pointer is a slider, with increase and decrease actions.
- A data grid reads its cells in reading order, with which are selected. Headers say how they're sorted and filtered and offer actions to move their column; editable cells offer an "Edit" action. See [Screen readers](grid/selection-and-keyboard.md#screen-readers).
- A sparkline reads as a summary, such as "Sparkline, 30 points, low 12, high 48, last 41".

## Touch targets

Legend items and draggable pointers respond within the platform's minimum touch target, however small they're drawn: 48 logical pixels on Android, 44 on iOS and 24 on desktop. The legend, the gauges and sparklines are tested against Flutter's tap target, labelled target and text contrast guidelines.

## Text, direction and motion

- **Text size.** Labels, legends and tooltips follow the platform's text scale.
- **Right-to-left.** Tick labels and legends follow the text direction. A chart's plot isn't mirrored: x grows to the right, as in charts in right-to-left publications. A horizontal linear gauge runs right to left, like a slider. The data grid mirrors whole: columns run from the right, with pinned columns on the right edge.
- **Reduced motion.** Gauge pointers jump instead of animating when the platform asks for less motion.

## Contrast

On white, default text has at least 4.5:1 contrast, and axis lines, ticks, pointers and bars at least 3:1, as WCAG 2.2 asks. Grid lines and gauge tracks stay faint on purpose. See [Theming](theming.md#colour-and-contrast) for the palette.
