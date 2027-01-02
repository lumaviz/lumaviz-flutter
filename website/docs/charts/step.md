---
title: Flutter step line chart
description: Draw a Flutter step line chart for prices, settings and states that hold until they change, stepping after, before or between points. Code to copy and every option.
image: images/line-area-step.png
---

# Step line chart

A line that moves in steps. Use it for a value that holds until it changes: a price, a setting, a stock level.

[[sample charts/step:chart]]

## Where it steps

| `mode` | The value applies |
| --- | --- |
| `LvStepMode.after`, the default | From its point until the next one |
| `LvStepMode.before` | From the previous point up to its own |
| `LvStepMode.middle` | Halfway to each side |

## Options

[[options LvStepLineSeries]]
