// The Lumaviz gallery: a home page, a page for every sample with its code,
// whole screens, and a playground, on Flutter's widgets layer.
//
//   flutter run -d chrome     (or macos, or a phone)
//
// Samples are small files in lib/samples. lib/src/catalog.dart lists them,
// and the address names the page: #/charts/line, #/playground/chart.
//
// Widget previews of the components are in lib/previews.dart:
//
//   flutter widget-preview start

import 'package:flutter/widgets.dart';

import 'src/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    GalleryApp(
      initialRoute: WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    ),
  );
}
