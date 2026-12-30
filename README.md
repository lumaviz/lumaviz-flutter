# Lumaviz for Flutter

[![CI](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml/badge.svg)](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml)

Free, fast Flutter components for large datasets: **charts, a data grid and gauges** that share one engine, build on `package:flutter/widgets.dart` alone, and are benchmarked at a million rows and points.

> **Status: on [pub.dev](https://pub.dev/packages/lumaviz_grid).** Charts and Gauges v1 (0.1.2) and the data grid v1 (`lumaviz_grid` 0.1.0) are out, with the shared core and the Material and Cupertino adapters (0.1.3). On a Pixel 7 Pro, a 1M-point line chart pans and zooms in 5 to 7 ms a frame and a fling over a 1M-row grid takes 6.2 ms, inside the 120 Hz budget; the grid misses two of its budgets there ([performance](https://lumaviz.github.io/lumaviz-flutter/grid/performance/)). The plan's mid-range and low-end reference phones follow. See the [plan](docs/plan.md).

```sh
flutter pub add lumaviz_charts lumaviz_core   # charts
flutter pub add lumaviz_grid lumaviz_core     # data grid
flutter pub add lumaviz_gauges                # gauges
```

**[Documentation](https://lumaviz.github.io/lumaviz-flutter/)** · **[Live gallery](https://lumaviz.github.io/lumaviz-flutter/demo/)** · **[Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart)** · [pub.dev](https://pub.dev/packages/lumaviz_charts)

[![Zooming into a line chart of one million points](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/clips/zoom-pan.gif)](https://lumaviz.github.io/lumaviz-flutter/charts/zoom-and-pan/)

| [Charts](https://lumaviz.github.io/lumaviz-flutter/charts/) | [Data grid](https://lumaviz.github.io/lumaviz-flutter/grid/) | [Gauges](https://lumaviz.github.io/lumaviz-flutter/gauges/) |
| :---: | :---: | :---: |
| [![Line, area and step series with a trackball](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/line-area-step.png)](https://lumaviz.github.io/lumaviz-flutter/charts/series/) | [![A million orders in a data grid, sorted by total](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/grid.png)](https://lumaviz.github.io/lumaviz-flutter/grid/) | [![A speedometer, a thermostat and a progress ring](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/radial-gauges.png)](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/) |

The [gallery](apps/gallery) shows every component: `cd apps/gallery && flutter run -d chrome`.

## Goals

1. **Free forever.** BSD-3-Clause, no revenue limits, no licence keys.
2. **Fast at scale.** 1M-row grids and 1M-point charts stay inside the frame budget, measured on real phones.
3. **Customisable without forking.** Every visual piece can be replaced through a builder or painter.
4. **Works with any design system,** with or without Material or Cupertino.
5. **Maintainable by the community.** RFCs, ADRs and CI gates, so anyone can own a package.

## Packages

| Package | What it is | v1 scope |
| --- | --- | --- |
| `lumaviz_core` | Shared engine | Scales, data sources, theme tokens, behaviours |
| `lumaviz_charts` | Cartesian charts | Line, area, bar, scatter and step; zoom and pan; trackball; live streaming; downsampling |
| `lumaviz_gauges` | Gauges | Radial and linear gauges; ranges; pointers; annotations |
| `lumaviz_grid` | Data grid | Sort, filter, search, group; pinned rows and columns; editing; keyboard navigation; content-sized rows; pages; CSV export; right to left |
| `lumaviz_material` | Adapter | Material themes onto Lumaviz tokens |
| `lumaviz_cupertino` | Adapter | Cupertino themes onto Lumaviz tokens |

## Development

You need Flutter 3.47 or newer.

```sh
dart pub get                 # resolves the whole workspace
dart run melos run analyze
dart run melos run test
```

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Questions go to [Discussions](https://github.com/lumaviz/lumaviz-flutter/discussions).

## Repository map

- `packages/`: the six packages above
- `docs/plan.md`: scope, roadmap and decisions
- `docs/adr/`: architecture decision records
- `rfcs/`: proposals for new components and core API changes
- `spikes/`: throwaway experiments that informed a decision (not part of the workspace)
- `brand/`: logo files

## Licence

[BSD-3-Clause](LICENSE)
