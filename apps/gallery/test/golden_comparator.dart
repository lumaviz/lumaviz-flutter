import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter_test/flutter_test.dart';

/// How far one channel of a pixel may differ, out of 255. Anti-aliased edges
/// differ by less than this from one platform to another.
const int channelTolerance = 64;

/// The share of an image's pixels that may differ by more than that.
const double pixelTolerance = 0.0005;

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
  int different = 0;
  for (int i = 0; i < a.length; i += 4) {
    for (int c = i; c < i + 4; c++) {
      if ((a[c] - b[c]).abs() > channelTolerance) {
        different++;
        break;
      }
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
