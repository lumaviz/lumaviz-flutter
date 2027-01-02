// Shows widgets at a fixed size, in Roboto, and writes what they look like
// to build/media. media_test.dart and samples_test.dart render with it.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gallery/src/theme.dart';
import 'package:lumaviz_gallery/src/widgets.dart';

const double pixelRatio = 2;
const String sceneFont = 'Roboto';
final GlobalKey _frameKey = GlobalKey();
final String mediaOut = '${Directory.current.path}/build/media';

Future<void> loadFonts() async {
  final String fonts = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final String root)
      '$root/bin/cache/artifacts/material_fonts',
    '${File(Platform.resolvedExecutable).parent.parent.parent.path}'
        '/material_fonts',
  ].firstWhere((String p) => Directory(p).existsSync());
  // Text that names no font gets the test font, so that is Roboto too.
  for (final String family in <String>[sceneFont, 'FlutterTest']) {
    final FontLoader loader = FontLoader(family);
    for (final String face in <String>['Regular', 'Medium', 'Bold']) {
      final Uint8List bytes = File('$fonts/Roboto-$face.ttf').readAsBytesSync();
      loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  final FontLoader mono = FontLoader('RobotoMono')
    ..addFont(rootBundle.load('fonts/RobotoMono-Regular.ttf'));
  await mono.load();
}

TextStyle _withFont(TextStyle s) => s.copyWith(fontFamily: sceneFont);

LvThemeData _themed(LvThemeData t) => t.copyWith(
  chart: t.chart.copyWith(
    labelStyle: _withFont(t.chart.labelStyle),
    tooltipTextStyle: _withFont(t.chart.tooltipTextStyle),
    legendTextStyle: _withFont(t.chart.legendTextStyle),
  ),
  gauge: t.gauge.copyWith(labelStyle: _withFont(t.gauge.labelStyle)),
  grid: t.grid.copyWith(
    headerTextStyle: _withFont(t.grid.headerTextStyle),
    cellTextStyle: _withFont(t.grid.cellTextStyle),
  ),
);

Future<void> showScene(
  WidgetTester tester,
  Widget child, {
  String? title,
  Size size = const Size(800, 450),
  GalleryColors colors = GalleryColors.light,
  EdgeInsets padding = const EdgeInsets.fromLTRB(20, 16, 20, 16),
}) async {
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = size * pixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: GalleryTheme(
        colors: colors,
        child: LvTheme(
          data: _themed(colors.components),
          child: DefaultTextStyle(
            style: TextStyle(
              fontFamily: sceneFont,
              fontSize: 14,
              color: colors.text,
            ),
            child: RepaintBoundary(
              key: _frameKey,
              child: ColoredBox(
                color: colors.surface,
                child: Padding(
                  padding: padding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (title != null) ...<Widget>[
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Expanded(child: child),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<TestGesture> addMouse(WidgetTester tester) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

/// Hovers the mouse at a fraction of the chart's box.
Future<void> hover(WidgetTester tester, double fx, double fy) async {
  final Rect box = tester.getRect(find.byType(LvCartesianChart).first);
  final TestGesture mouse = await addMouse(tester);
  await mouse.moveTo(
    Offset(box.left + box.width * fx, box.top + box.height * fy),
  );
  await tester.pump();
}

/// Hovers the mouse over a data value.
Future<void> hoverValue(WidgetTester tester, double x, double y) async {
  final RenderLvCartesianChart chart = tester.allRenderObjects
      .whereType<RenderLvCartesianChart>()
      .first;
  final Offset at = chart.localToGlobal(Offset(chart.mapX(x), chart.mapY(y)));
  final TestGesture mouse = await addMouse(tester);
  await mouse.moveTo(at);
  await tester.pump();
}

/// Lets a sort, filter or grouping finish: its slices run after frames,
/// and its isolate between them.
Future<void> settle(WidgetTester tester, {int frames = 150}) async {
  for (int i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

Future<void> gridKeys(
  WidgetTester tester,
  List<LogicalKeyboardKey> keys,
) async {
  for (final LogicalKeyboardKey key in keys) {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }
}

Future<void> capture(WidgetTester tester, String name, {String? dir}) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_frameKey));
  final ByteData? bytes = await tester.runAsync<ByteData?>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return data;
  });
  File('${dir ?? '$mediaOut/images'}/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}
