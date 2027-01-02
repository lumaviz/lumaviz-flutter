# Lumaviz for Flutter

[![Lumaviz: charts, a data grid and gauges for Flutter](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/banner.webp)](https://lumaviz.github.io/lumaviz-flutter/)

Charts, a data grid and gauges for Flutter that stay fast with a million points or rows. Free and open source, on Flutter's widgets layer, so they fit any design system.

[![CI](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml/badge.svg)](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml)
[![lumaviz_charts](https://img.shields.io/pub/v/lumaviz_charts.svg?label=lumaviz_charts)](https://pub.dev/packages/lumaviz_charts)
[![lumaviz_grid](https://img.shields.io/pub/v/lumaviz_grid.svg?label=lumaviz_grid)](https://pub.dev/packages/lumaviz_grid)
[![lumaviz_gauges](https://img.shields.io/pub/v/lumaviz_gauges.svg?label=lumaviz_gauges)](https://pub.dev/packages/lumaviz_gauges)

**[Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/)** · **[Documentation](https://lumaviz.github.io/lumaviz-flutter/)** · **[Catalogue](https://lumaviz.github.io/lumaviz-flutter/catalogue/)** · **[Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart)**

## Components

| [Charts](https://lumaviz.github.io/lumaviz-flutter/charts/) | [Data grid](https://lumaviz.github.io/lumaviz-flutter/grid/) | [Gauges](https://lumaviz.github.io/lumaviz-flutter/gauges/) |
| :---: | :---: | :---: |
| [![A line chart with a legend and a trackball](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-line.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/) | [![A data grid with chips, meters and sparklines](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-cell_builders.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/) | [![A speedometer](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-speedometer.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/) |
| [Live data](https://lumaviz.github.io/lumaviz-flutter/charts/real-time/) | [Groups, sorting, editing](https://lumaviz.github.io/lumaviz-flutter/grid/groups/) | [Sliders and levels](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/) |
| [![Three sensors streaming](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-live.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/real-time/) | [![Orders grouped by status](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-groups.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/groups/) | [![A range slider](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-slider.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/) |

See all of them in the [catalogue](https://lumaviz.github.io/lumaviz-flutter/catalogue/), and [what's there and what isn't yet](https://lumaviz.github.io/lumaviz-flutter/features/).

[![A dashboard made of Lumaviz charts, a gauge and a data grid](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/showcase-shop_dashboard.webp)](https://lumaviz.github.io/lumaviz-flutter/demo/#/showcase/shop_dashboard)

## Get started

Take the packages you need. They need Flutter 3.47 or later.

```sh
flutter pub add lumaviz_charts lumaviz_core   # charts
flutter pub add lumaviz_grid lumaviz_core     # data grid
flutter pub add lumaviz_gauges                # gauges
```

```dart
LvCartesianChart(
  legend: const LvLegend(),
  trackballBehavior: const LvTrackballBehavior(),
  series: [LvLineSeries(name: 'Revenue', data: revenue)],
)
```

[Getting started](https://lumaviz.github.io/lumaviz-flutter/getting-started/) goes from here to a first chart, grid and gauge, step by step.

## Packages

| Package | What it is |
| --- | --- |
| [`lumaviz_charts`](packages/lumaviz_charts) | Line, area, step, bar and scatter charts, sparklines, and chart types of your own |
| [`lumaviz_grid`](packages/lumaviz_grid) | A data grid: sort, filter, search, group, select, edit, pages, CSV |
| [`lumaviz_gauges`](packages/lumaviz_gauges) | Radial and linear gauges, animated and draggable |
| [`lumaviz_core`](packages/lumaviz_core) | What they share: data sources, scales, formatters and theme tokens |
| [`lumaviz_material`](packages/lumaviz_material) | Takes colours and type from a Material theme |
| [`lumaviz_cupertino`](packages/lumaviz_cupertino) | Takes colours and type from a Cupertino theme |

## Goals

1. **Free forever.** BSD-3-Clause, no revenue limits, no licence keys.
2. **Fast at scale.** Measured on real phones, with [the results published](https://lumaviz.github.io/lumaviz-flutter/performance/), the misses too.
3. **Yours to change.** Every visual piece can be replaced through a builder or painter.
4. **Any design system,** with or without Material or Cupertino.
5. **Kept by its community.** RFCs, decision records and CI gates, so anyone can own a package.

## Development

You need Flutter 3.47 or newer.

```sh
dart pub get                 # resolves the whole workspace
dart run melos run analyze
dart run melos run test
```

Every sample in the demo and the docs is a file in [`apps/gallery/lib/samples`](apps/gallery). Run them with `cd apps/gallery && flutter run -d chrome`.

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

## Repository map

- `packages/`: the six packages above
- `docs/plan.md`: scope, roadmap and decisions
- `docs/adr/`: architecture decision records
- `rfcs/`: proposals for new components and core API changes
- `spikes/`: throwaway experiments that informed a decision (not part of the workspace)
- `brand/`: logo files

## Help and feedback

- Ask a question in [Discussions](https://github.com/lumaviz/lumaviz-flutter/discussions).
- Report a bug or ask for a feature in [Issues](https://github.com/lumaviz/lumaviz-flutter/issues).
- Send a fix: start with [CONTRIBUTING](https://github.com/lumaviz/lumaviz-flutter/blob/main/CONTRIBUTING.md).

## Licence

[BSD-3-Clause](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE), the licence Flutter itself uses. Free for any use, with no licence key and no limit on company size or revenue.
