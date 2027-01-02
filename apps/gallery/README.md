# Lumaviz demo

Every Lumaviz component, running, with its code: a catalogue with search, a page for each sample, two whole screens, and a playground. Built on Flutter's widgets layer only. Live at https://lumaviz.github.io/lumaviz-flutter/demo/. Not published.

```sh
flutter run -d chrome          # or macos, or a phone
flutter widget-preview start   # previews in lib/previews.dart
```

## Samples

A sample is one file in `lib/samples/` with one public widget. The same file is what the demo runs, the code it shows, the code in the documentation, and the source of the pictures in the docs and READMEs.

To add one:

1. Write `lib/samples/<group>/<name>.dart`. Keep it short, and runnable when copied into an app.
2. Mark the part the docs should show with `// --8<-- [start:chart]` and `// --8<-- [end:chart]`. The demo hides these lines.
3. Add a `Sample` to `lib/src/catalog.dart`, with the docs page it belongs to.
4. Run `tool/make_samples.sh` for its pictures, light and dark. It needs `cwebp`.
5. Show it on its docs page with `[[sample <group>/<name>:chart]]`. `website/hooks.py` lists what else a page can use.

The tests build every sample, wide and narrow, and fail if a file isn't in the catalogue.

## Addresses

| Address | Shows |
| --- | --- |
| `#/` | The catalogue |
| `#/charts/line` | A sample with its code |
| `#/embed/charts/line?theme=dark` | The sample alone, as the docs embed it |
| `#/playground/chart` | The playground, on `chart`, `sparkline`, `radial-gauge` or `linear-gauge` |

## Playground

Controls for every option of a chart, a sparkline or a gauge, a live preview, and the Dart code it writes, with only the options you changed. Its sliders are `LvLinearGauge`s with a draggable marker. The code is set in Roboto Mono (`fonts/`, SIL Open Font License 1.1).

## Other pictures and clips

`tool/make_media.sh` renders the older pictures, the clips and most pub.dev screenshots. READMEs already published on pub.dev link to the files in `website/docs/assets/images` and `clips`, so don't delete those.
