import 'package:flutter/widgets.dart';

import '../src/widgets.dart';

/// The button the samples use. Any button does: Lumaviz needs no design
/// system, so the gallery brings a plain one of its own.
class SampleButton extends StatelessWidget {
  const SampleButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.selected = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) =>
      GalleryButton(label: label, onPressed: onPressed, selected: selected);
}
