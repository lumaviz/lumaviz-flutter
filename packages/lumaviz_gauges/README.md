# Lumaviz Gauges

[![Lumaviz: charts, a data grid and gauges for Flutter](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/banner.webp)](https://lumaviz.github.io/lumaviz-flutter/)

Radial and linear gauges for Flutter: speedometers, thermostats, progress rings, levels, sliders and thermometers, with pointers that animate and can be dragged.

[![pub package](https://img.shields.io/pub/v/lumaviz_gauges.svg)](https://pub.dev/packages/lumaviz_gauges)
[![CI](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml/badge.svg)](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml)
[![Licence: BSD-3-Clause](https://img.shields.io/badge/licence-BSD--3--Clause-blue.svg)](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE)

**[Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/#/gauges/speedometer)** · **[Documentation](https://lumaviz.github.io/lumaviz-flutter/gauges/)** · **[Catalogue](https://lumaviz.github.io/lumaviz-flutter/catalogue/#radial-gauges)** · **[Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/radial-gauge)**

## Contents

- [What you can build](#what-you-can-build)
- [Features](#features)
- [Get started](#get-started)
- [Make it draggable](#make-it-draggable)
- [A linear gauge](#a-linear-gauge)
- [Useful links](#useful-links)
- [Help and feedback](#help-and-feedback)
- [Licence](#licence)

## What you can build

| [Speedometer](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#speedometer) | [Thermostat](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#thermostat) | [Progress rings](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#progress-rings) |
| :---: | :---: | :---: |
| [![A needle over coloured bands](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-speedometer.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#speedometer) | [![A dial with a handle to drag](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-thermostat.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#thermostat) | [![Three rings, one inside the other](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-progress_ring.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#progress-rings) |
| [Half circle](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#half-circle) | [Two scales](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#two-scales-on-one-dial) | [Your own needle](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#a-needle-of-your-own) |
| [![A score on coloured bands](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-half_circle.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#half-circle) | [![Bar and psi on one dial](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-two_scales.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#two-scales-on-one-dial) | [![A compass with a painted needle](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-custom_needle.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#a-needle-of-your-own) |
| [Level](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/#level) | [Range slider](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/#range-slider) | [Thermometer](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/#thermometer) |
| [![A battery level with a limit marker](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-linear_levels.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/#level) | [![Two handles with a bar between them](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-slider.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/#range-slider) | [![An upright gauge in Celsius and Fahrenheit](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-thermometer.webp)](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/#thermometer) |

## Features

- **[Radial](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/):** any arc, from a few degrees to a full circle.
- **[Linear](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/):** across or up, in either direction.
- **Scales:** several axes on one gauge, ticks on round values, coloured bands, label formats of your own.
- **[Pointers](https://lumaviz.github.io/lumaviz-flutter/gauges/pointers/):** needles, markers and bars, or your own painter. They animate to new values.
- **[Dragging](https://lumaviz.github.io/lumaviz-flutter/gauges/pointers/#dragging):** by touch, mouse, arrow keys or a screen reader.
- **Annotations:** any widget, at an angle or a value.
- **Light:** a moving pointer repaints only the pointer layer.
- **[Theming](https://lumaviz.github.io/lumaviz-flutter/theming/) and [accessibility](https://lumaviz.github.io/lumaviz-flutter/accessibility/)**, as in the rest of Lumaviz.
- **Every platform:** Android, iOS, web, Windows, macOS and Linux.

## Get started

**1. Add the package.** It needs Flutter 3.47 or later.

```sh
flutter pub add lumaviz_gauges
```

**2. Import it.**

```dart
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
```

**3. Give the gauge an axis and a pointer.**

```dart
SizedBox(
  width: 240,
  height: 240,
  child: LvRadialGauge(
    semanticLabel: 'Speed',
    axes: const [
      LvArcAxis(
        max: 200,
        ranges: [
          LvRangeBand(from: 0, to: 120),
          LvRangeBand(from: 120, to: 160),
          LvRangeBand(from: 160, to: 200),
        ],
      ),
    ],
    pointers: [LvGaugeNeedle(value: speed)],
    annotations: [
      LvRadialAnnotation(
        angle: 180,
        radius: 0.45,
        child: Text('${speed.round()} km/h'),
      ),
    ],
  ),
)
```

Change `speed`, and the needle animates to it. Angles are in degrees, clockwise from 12 o'clock.

[![A speedometer needle and a fuel bar animating to new values](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/clips/gauges.gif)](https://lumaviz.github.io/lumaviz-flutter/gauges/pointers/)

## Make it draggable

The gauge reports the new value, and you pass it back, as with a `Slider`:

```dart
LvGaugeMarker(
  value: target,
  draggable: true,
  step: 0.5,
  semanticLabel: 'Target',
  onChanged: (value) => setState(() => target = value),
)
```

## A linear gauge

```dart
LvLinearGauge(
  semanticLabel: 'Battery',
  axes: const [
    LvLinearAxis(ranges: [LvRangeBand(from: 0, to: 20)]),
  ],
  pointers: [LvGaugeBar(value: charge, thickness: 10)],
)
```

`orientation: Axis.vertical` stands it up.

## Useful links

| | |
| --- | --- |
| [Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/#/gauges/speedometer) | Every sample, running, with its code |
| [Documentation](https://lumaviz.github.io/lumaviz-flutter/gauges/) | Axes, pointers and dragging, with every option |
| [Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/radial-gauge) | Change any option, copy the code |
| [API reference](https://pub.dev/documentation/lumaviz_gauges/latest/) | Every class |
| [lumaviz_charts](https://pub.dev/packages/lumaviz_charts) | Charts and sparklines |
| [lumaviz_grid](https://pub.dev/packages/lumaviz_grid) | A data grid for a million rows |

## Help and feedback

- Ask a question in [Discussions](https://github.com/lumaviz/lumaviz-flutter/discussions).
- Report a bug or ask for a feature in [Issues](https://github.com/lumaviz/lumaviz-flutter/issues).
- Send a fix: start with [CONTRIBUTING](https://github.com/lumaviz/lumaviz-flutter/blob/main/CONTRIBUTING.md).

## Licence

[BSD-3-Clause](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE), the licence Flutter itself uses. Free for any use, with no licence key and no limit on company size or revenue.
