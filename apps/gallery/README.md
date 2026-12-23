# Lumaviz gallery

A page per Lumaviz component, built on Flutter's widgets layer only: line, area and step series with zoom, pan, trackball and legend; bars and scatter; date-time and log axes; custom series renderers; live data at 1,000 points a second; sparklines; and the radial and linear gauges. A button switches between light and dark tokens.

The **Playground** page holds every component with every option: controls for series, axes, interactions, pointers and theme, a live preview, and the Dart code it writes, with only the options you changed, ready to copy. Links open it on one component: `#/playground/chart`, `sparkline`, `radial-gauge` or `linear-gauge`. Its sliders are `LvLinearGauge`s with a draggable marker. The code is set in Roboto Mono (`fonts/`, SIL Open Font License 1.1).

Live at https://lumaviz.github.io/lumaviz-flutter/demo/.

```sh
flutter run -d chrome          # or macos, or a phone
flutter widget-preview start   # previews in lib/previews.dart
```

The previews show each component at 200% text and right to left as well. Not published.
