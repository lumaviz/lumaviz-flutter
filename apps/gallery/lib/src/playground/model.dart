import 'package:flutter/widgets.dart';

/// One component in the playground: its settings, a live preview, the
/// controls that change it and the code that builds it.
abstract class PlaygroundModel extends ChangeNotifier {
  /// The tab's label.
  String get title;

  /// The name in links: `#/playground/<slug>`.
  String get slug;

  /// One line on what the component is for.
  String get summary;

  /// Ready-made settings, by name.
  Map<String, VoidCallback> get presets => const <String, VoidCallback>{};

  /// The component, as the settings make it.
  Widget buildPreview(BuildContext context);

  /// The groups of controls.
  List<Widget> buildKnobs(BuildContext context);

  /// Dart code for the component, with only the options that differ from
  /// their defaults.
  String code();

  /// Puts every setting back to its default.
  void reset();

  /// Runs [change] and redraws.
  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}

/// Colours the playground offers for series and pointers.
const List<Color> swatches = <Color>[
  Color(0xFF0072B2),
  Color(0xFFD55E00),
  Color(0xFF009E73),
  Color(0xFFCC79A7),
  Color(0xFF6366F1),
  Color(0xFF64748B),
];
