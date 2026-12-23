import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../widgets.dart';
import 'chart_model.dart';
import 'controls.dart';
import 'gauge_model.dart';
import 'model.dart';
import 'sparkline_model.dart';

/// Which playground component a link asked for, such as `radial-gauge` in
/// `#/playground/radial-gauge`.
class PlaygroundRoute extends InheritedWidget {
  /// Gives [slug] to the playground below.
  const PlaygroundRoute({super.key, required this.slug, required super.child});

  /// The component's slug, or null for the first.
  final String? slug;

  /// The slug above [context], if any.
  static String? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PlaygroundRoute>()?.slug;

  @override
  bool updateShouldNotify(PlaygroundRoute oldWidget) => slug != oldWidget.slug;
}

/// Every component with every option: pick one, change it with the
/// controls, and copy the code.
class PlaygroundDemo extends StatefulWidget {
  /// The playground, opening on the component a [PlaygroundRoute] names.
  const PlaygroundDemo({super.key});

  @override
  State<PlaygroundDemo> createState() => _PlaygroundDemoState();
}

class _PlaygroundDemoState extends State<PlaygroundDemo> {
  final List<PlaygroundModel> _models = <PlaygroundModel>[
    ChartModel(),
    SparklineModel(),
    RadialModel(),
    LinearModel(),
  ];
  int _selected = 0;
  bool _routed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_routed) {
      _routed = true;
      final String? slug = PlaygroundRoute.of(context);
      final int i = _models.indexWhere((PlaygroundModel m) => m.slug == slug);
      if (i >= 0) {
        _selected = i;
      }
    }
  }

  @override
  void dispose() {
    for (final PlaygroundModel model in _models) {
      model.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final PlaygroundModel model = _models[_selected];
    final Widget tabs = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        for (int i = 0; i < _models.length; i++)
          GalleryButton(
            label: _models[i].title,
            selected: i == _selected,
            onPressed: () => setState(() => _selected = i),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FocusTraversalGroup(child: tabs),
          const SizedBox(height: 12),
          Expanded(
            child: ListenableBuilder(
              listenable: model,
              builder: (BuildContext context, Widget? _) =>
                  _Layout(key: ValueKey<PlaygroundModel>(model), model: model),
            ),
          ),
        ],
      ),
    );
  }
}

class _Layout extends StatelessWidget {
  const _Layout({super.key, required this.model});

  final PlaygroundModel model;

  @override
  Widget build(BuildContext context) {
    final Widget preview = DemoPanel(
      title: model.title,
      caption: model.summary,
      actions: <Widget>[GalleryButton(label: 'Reset', onPressed: model.reset)],
      child: RepaintBoundary(child: model.buildPreview(context)),
    );
    final Widget code = CodeView(code: model.code());
    final List<Widget> knobs = <Widget>[
      if (model.presets.isNotEmpty)
        KnobSection(
          title: 'Start from',
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final MapEntry<String, VoidCallback> p
                    in model.presets.entries)
                  GalleryButton(label: p.key, onPressed: p.value),
              ],
            ),
          ],
        ),
      ...model.buildKnobs(context),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth >= 860) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(flex: 3, child: preview),
                    const SizedBox(height: 12),
                    Expanded(flex: 2, child: code),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(width: 320, child: _KnobPanel(children: knobs)),
            ],
          );
        }
        return ListView(
          children: <Widget>[
            SizedBox(height: 360, child: preview),
            const SizedBox(height: 12),
            _KnobPanel(scrolls: false, children: knobs),
            const SizedBox(height: 12),
            SizedBox(height: 420, child: code),
          ],
        );
      },
    );
  }
}

// Every control is built at once, not lazily, so Tab reaches each one.
class _KnobPanel extends StatelessWidget {
  const _KnobPanel({required this.children, this.scrolls = true});

  final List<Widget> children;
  final bool scrolls;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final Widget column = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: FocusTraversalGroup(
        child: scrolls ? SingleChildScrollView(child: column) : column,
      ),
    );
  }
}
