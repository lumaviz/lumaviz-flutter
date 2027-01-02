// Renders a picture of every sample, in the light and the dark theme, for
// the docs site, the READMEs and the API docs. Run through
// tool/make_samples.sh, which turns them into WebP.
//
//   flutter test media/samples_test.dart
//
// Pictures go to build/media/samples/charts-line.png and -dark.png.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_gallery/src/catalog.dart';
import 'package:lumaviz_gallery/src/theme.dart';
import 'package:lumaviz_gallery/src/widgets.dart';

import 'host.dart';

/// What to do with a sample before its picture is taken.
final Map<String, Future<void> Function(WidgetTester)> _before =
    <String, Future<void> Function(WidgetTester)>{
      'charts/line': (WidgetTester t) => hover(t, 0.56, 0.5),
      'charts/area': (WidgetTester t) => hover(t, 0.6, 0.5),
      'charts/step': (WidgetTester t) => hover(t, 0.55, 0.5),
      'charts/bar': (WidgetTester t) => hoverValue(t, 6, 70),
      'charts/combination': (WidgetTester t) => hover(t, 0.72, 0.5),
      'charts/axis_time': (WidgetTester t) => hover(t, 0.55, 0.5),
      'charts/axis_log': (WidgetTester t) => hover(t, 0.5, 0.5),
      'charts/zoom_pan': (WidgetTester t) => hover(t, 0.62, 0.5),
      'charts/trackball': (WidgetTester t) => hover(t, 0.67, 0.5),
      'charts/live': (WidgetTester t) => hover(t, 0.45, 0.5),
      'charts/lollipop': (WidgetTester t) => hoverValue(t, 5, 8.8),
      'grid/csv': (WidgetTester t) async {
        await t.tap(find.text('Export selected'));
        await settle(t, frames: 20);
      },
    };

void main() {
  setUpAll(loadFonts);

  for (final Sample sample in allSamples) {
    for (final bool dark in <bool>[false, true]) {
      final String name =
          '${sample.id.replaceAll('/', '-')}${dark ? '-dark' : ''}';
      testWidgets(name, (WidgetTester tester) async {
        final bool whole = showcases.contains(sample);
        await showScene(
          tester,
          Builder(builder: sample.thumbnail ?? sample.builder),
          size: whole
              ? Size(1280, sample.height)
              : Size(800, sample.height.clamp(260, 440)),
          colors: dark ? GalleryColors.dark : GalleryColors.light,
        );
        // Sorts, filters and groups finish after a few frames.
        if (sample.id.startsWith('grid/') || whole) {
          await settle(tester, frames: 20);
        }
        await _before[sample.id]?.call(tester);
        await tester.pump(const Duration(milliseconds: 600));
        await capture(tester, name, dir: '$mediaOut/samples');
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('banner', (WidgetTester tester) async {
    await showScene(
      tester,
      const _Banner(),
      size: const Size(1280, 400),
      colors: GalleryColors.dark,
      padding: EdgeInsets.zero,
    );
    await settle(tester, frames: 20);
    await tester.pump(const Duration(milliseconds: 600));
    await capture(tester, 'banner', dir: '$mediaOut/samples');
    await tester.pumpWidget(const SizedBox());
  });
}

/// The name over real components, for the top of the READMEs.
class _Banner extends StatelessWidget {
  const _Banner();

  Widget _card(String id, Size size) => Container(
    width: 290,
    height: 290 * size.height / size.width,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: GalleryColors.dark.surface,
      border: Border.all(color: const Color(0xFF2B3750)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: FittedBox(
      child: SizedBox.fromSize(
        size: size,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Builder(builder: sampleAt('/$id')!.builder),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFF0B1022),
    padding: const EdgeInsetsDirectional.only(start: 56),
    child: Row(
      children: <Widget>[
        const SizedBox(
          width: 520,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  LogoMark(size: 64),
                  SizedBox(width: 20),
                  Text(
                    'Lumaviz',
                    style: TextStyle(fontSize: 56, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              SizedBox(height: 20),
              Text(
                'Charts, a data grid and gauges for Flutter.\n'
                'Free, open source, and quick with a million points.',
                style: TextStyle(
                  fontSize: 21,
                  height: 1.45,
                  color: Color(0xFFB4BCC8),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 40),
        Expanded(
          child: OverflowBox(
            maxHeight: 620,
            child: Row(
              children: <Widget>[
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _card('charts/gradient_area', const Size(560, 340)),
                    const SizedBox(height: 18),
                    _card('grid/cell_builders', const Size(680, 420)),
                    const SizedBox(height: 18),
                    _card('charts/bar', const Size(560, 340)),
                  ],
                ),
                const SizedBox(width: 18),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _card('gauges/two_scales', const Size(440, 400)),
                    const SizedBox(height: 18),
                    _card('charts/candlestick', const Size(560, 340)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
