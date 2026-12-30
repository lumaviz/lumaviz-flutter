// The Lumaviz gallery: a page per component, on Flutter's widgets layer.
//
//   flutter run -d chrome     (or macos, or a phone)
//
// The Playground page changes every option of every component and shows
// the code; links open it on one: #/playground/chart, sparkline,
// radial-gauge or linear-gauge. #/grid opens the data grid.
//
// Widget previews of the same components are in lib/previews.dart:
//
//   flutter widget-preview start

import 'package:flutter/widgets.dart';

import 'src/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // On the web, a link such as …/demo/#/playground/radial-gauge opens the
  // playground on that component.
  runApp(
    GalleryApp(
      initialRoute: WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    ),
  );
}
