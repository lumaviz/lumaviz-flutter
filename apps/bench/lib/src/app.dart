import 'package:flutter/widgets.dart';

/// A bare widgets-layer app; the chart fills the window.
class BenchApp extends StatelessWidget {
  const BenchApp({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFFFFFFFF),
    debugShowCheckedModeBanner: false,
    builder: (BuildContext context, Widget? _) =>
        ColoredBox(color: const Color(0xFFFFFFFF), child: child),
  );
}

/// Shows nothing until [BenchHostState.show], so first paint is measured on
/// its own.
class BenchHost extends StatefulWidget {
  const BenchHost({super.key, required this.builder});

  final Widget Function() builder;

  @override
  State<BenchHost> createState() => BenchHostState();
}

class BenchHostState extends State<BenchHost> {
  bool _shown = false;

  void show() => setState(() => _shown = true);

  @override
  Widget build(BuildContext context) =>
      _shown ? SizedBox.expand(child: widget.builder()) : const SizedBox();
}
