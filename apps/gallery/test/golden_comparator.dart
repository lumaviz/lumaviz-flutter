import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart' show FlutterError, TextStyle;
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gallery/src/theme.dart';

/// How far one channel of a pixel may differ, out of 255. Anti-aliased edges
/// differ by less than this from one platform to another.
const int channelTolerance = 64;

/// The share of an image's pixels that may differ by more than that.
const double pixelTolerance = 0.0005;

/// The colours of the text charts and gauges paint, in both themes.
///
/// Linux and Windows may put a glyph on whole pixels where macOS doesn't, so
/// the edges of text can be a pixel off. Beside these colours, that is let
/// pass; every other shape has to be in its place.
final Set<int> _textColors = <int>{
  for (final LvThemeData theme in <LvThemeData>[
    GalleryColors.light.components,
    GalleryColors.dark.components,
  ])
    for (final TextStyle style in <TextStyle>[
      theme.chart.labelStyle,
      theme.chart.legendTextStyle,
      theme.chart.tooltipTextStyle,
      theme.gauge.labelStyle,
    ])
      style.color!.toARGB32(),
};

/// A [TolerantComparator] for the directory [current] reads goldens from.
GoldenFileComparator tolerantComparator(GoldenFileComparator current) =>
    TolerantComparator(
      (current as LocalFileComparator).basedir.resolve('goldens_test.dart'),
    );

/// Compares goldens loosely enough that one set serves every platform and
/// Flutter version, and tightly enough that a missing line, a moved bar or a
/// changed colour fails.
///
/// The exact comparator would need a set for each platform, since they
/// anti-alias a little differently.
class TolerantComparator extends LocalFileComparator {
  /// Creates a comparator for goldens beside [testFile].
  TolerantComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final File file = File.fromUri(basedir.resolveUri(golden));
    if (!file.existsSync()) {
      throw TestFailure(
        '$golden does not exist. Run: flutter test --update-goldens',
      );
    }
    final Uint8List expected = await file.readAsBytes();
    final String? problem = await difference(imageBytes, expected);
    if (problem == null) return true;
    // Writes the images and their difference to test/failures/.
    final ComparisonResult exact = await GoldenFileComparator.compareLists(
      imageBytes,
      expected,
    );
    final String files = await generateFailureOutput(exact, golden, basedir);
    exact.dispose();
    throw FlutterError('$golden: $problem\n$files');
  }
}

/// What is wrong with [actual] against [expected], both PNGs, or null when
/// they match within the tolerances.
Future<String?> difference(Uint8List actual, Uint8List expected) async {
  final (int width, int height, Uint8List a) = await _pixels(actual);
  final (int w, int h, Uint8List b) = await _pixels(expected);
  if (width != w || height != h) {
    return 'the image is ${width}x$height, not ${w}x$h';
  }
  bool same(Uint8List p, int i, Uint8List q, int j) {
    for (int c = 0; c < 4; c++) {
      if ((p[i + c] - q[j + c]).abs() > channelTolerance) return false;
    }
    return true;
  }

  // The pixels in and around (x, y).
  Iterable<int> around(int x, int y) sync* {
    for (int v = math.max(0, y - 1); v <= math.min(h - 1, y + 1); v++) {
      for (int u = math.max(0, x - 1); u <= math.min(w - 1, x + 1); u++) {
        yield 4 * (v * w + u);
      }
    }
  }

  bool isText(Uint8List p, int i) => _textColors.contains(
    p[i + 3] << 24 | p[i] << 16 | p[i + 1] << 8 | p[i + 2],
  );

  // Whether pixel i of p is a blend of the pixels of q in near, which is what
  // an edge that moved by less than a pixel is.
  bool within(Uint8List p, int i, Uint8List q, Iterable<int> near) {
    for (int c = 0; c < 4; c++) {
      int low = 255;
      int high = 0;
      for (final int j in near) {
        low = math.min(low, q[j + c]);
        high = math.max(high, q[j + c]);
      }
      if (p[i + c] < low - channelTolerance) return false;
      if (p[i + c] > high + channelTolerance) return false;
    }
    return true;
  }

  int different = 0;
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final int i = 4 * (y * w + x);
      if (same(a, i, b, i)) continue;
      final Iterable<int> near = around(x, y);
      final bool textEdge =
          near.any((int j) => isText(a, j) || isText(b, j)) &&
          within(a, i, b, near) &&
          within(b, i, a, near);
      if (!textEdge) different++;
    }
  }
  final double share = different / (width * height);
  if (share <= pixelTolerance) return null;
  return '$different pixels differ (${(100 * share).toStringAsFixed(2)}%)';
}

Future<(int, int, Uint8List)> _pixels(Uint8List png) async {
  final ui.Codec codec = await ui.instantiateImageCodec(png);
  final ui.Image image = (await codec.getNextFrame()).image;
  final ByteData data = (await image.toByteData())!;
  final (int, int, Uint8List) pixels = (
    image.width,
    image.height,
    data.buffer.asUint8List(),
  );
  image.dispose();
  codec.dispose();
  return pixels;
}
