---
title: Flutter chart performance and benchmarks
description: Benchmarks of Lumaviz Flutter charts with a million points on a Pixel 7 Pro and a Mac. Frame times at 120 Hz, first paint, real-time streaming and memory.
image: images/line-million.png
---

# Performance

Lumaviz is built for large datasets, and its release gates are performance budgets. A release ships only when they pass.

## Release gates

| Scenario | Gate | Pixel 7 Pro | Mac (M4 Pro) |
| --- | --- | --- | --- |
| 1M-point line chart, pan | p95 frame under 8 ms | 5.1–5.5 ms | about 2 ms |
| 1M-point line chart, zoom | p95 frame under 8 ms | 6.0–7.3 ms | about 2 ms |
| Real-time, 5 series × 1,000 points/s | No dropped frames at 60 Hz | 5.5 ms p95 | 1.6 ms p95 |
| First paint of 100,000 points | Under 150 ms | 41–54 ms | 21 ms |
| Gauge pointer animation | Only the pointer layer repaints | ✓ | ✓ |

8.3 ms is a whole frame at 120 Hz, where build, layout and paint must all fit.

## How it's measured

- A benchmark app, `apps/bench` in the repository, runs each scenario in profile mode, in a fresh process for each chart setup, and records UI and raster thread times for every frame. The tables show the 95th percentile.
- Pan and zoom move a 1M-point random walk across a chart that fills the window (800 logical pixels wide on the Mac, 411 on the phone), one step per frame.
- The Pixel 7 Pro is a 2022 flagship (Tensor G2) running at 120 Hz, measured in portrait. Mid-range and low-end reference phones follow in a later release, and will be slower.
- Every result, including UI and raster thread times, memory and first paint for each series type, is in the [benchmark results](https://github.com/lumaviz/lumaviz-flutter/blob/main/apps/bench/results/summary.md).

## Why it's fast

- Your data is read in place: no object per point, nothing copied.
- Only visible points are read, found by binary search.
- Each pixel column keeps four points; a block summary of large data means a column reads whole blocks, not every point.
- The trackball, tooltip and gauge pointers draw on their own layers, so they never repaint the data.
- Real-time data lives in a ring buffer with incremental bounds, and the chart redraws once per frame.

See [Large datasets](charts/large-datasets.md) for the rules that keep your own charts in this range.
