import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'demos/charts.dart';
import 'demos/gauges.dart';
import 'demos/grid.dart';
import 'demos/live.dart';
import 'demos/renderers.dart';
import 'demos/sparklines.dart';
import 'playground/playground.dart';
import 'theme.dart';
import 'widgets.dart';

/// One page of the gallery.
@immutable
class Demo {
  const Demo(this.title, this.summary, this.builder);

  final String title;
  final String summary;
  final WidgetBuilder builder;
}

/// Every page, in the order of the menu.
final List<Demo> demos = <Demo>[
  Demo(
    'Line and area',
    'Line, area and step series; zoom, pan, trackball and legend.',
    (BuildContext context) => const LineDemo(),
  ),
  Demo(
    'Bars and scatter',
    'Bars on a category axis, and scatter data in any order.',
    (BuildContext context) => const BarScatterDemo(),
  ),
  Demo(
    'Axes',
    'Date-time and log axes, reading app models through mappers.',
    (BuildContext context) => const AxesDemo(),
  ),
  Demo(
    'Custom renderers',
    'Series drawn your own way, at a million points, without forking.',
    (BuildContext context) => const RendererDemo(),
  ),
  Demo(
    'Live data',
    'Ring buffers fed at 1,000 points a second, with follow mode.',
    (BuildContext context) => const LiveDemo(),
  ),
  Demo(
    'Sparklines',
    'Small charts for tiles, table cells and long lists.',
    (BuildContext context) => const SparklineDemo(),
  ),
  Demo(
    'Data grid',
    'Up to a million rows: sort, search, group, select, edit, pages, CSV.',
    (BuildContext context) => const GridDemo(),
  ),
  Demo(
    'Radial gauge',
    'Arc axes, ranges, needle, marker and bar pointers, annotations.',
    (BuildContext context) => const RadialGaugeDemo(),
  ),
  Demo(
    'Linear gauge',
    'Horizontal and vertical axes, bars, markers, drag and annotations.',
    (BuildContext context) => const LinearGaugeDemo(),
  ),
  Demo(
    'Playground',
    'Every option of every component, live, with the code to copy.',
    (BuildContext context) => const PlaygroundDemo(),
  ),
];

/// The page a link opens, such as `/playground/radial-gauge` from
/// `#/playground/radial-gauge` or `/grid` from `#/grid`, and the
/// playground component it names.
({int demo, String? component}) parseRoute(String route) {
  final List<String> parts = route
      .split('/')
      .where((String p) => p.isNotEmpty)
      .toList();
  if (parts.length == 1 && parts.first == 'grid') {
    return (
      demo: demos.indexWhere((Demo d) => d.title == 'Data grid'),
      component: null,
    );
  }
  if (parts.isNotEmpty && parts.first == 'playground') {
    return (
      demo: demos.indexWhere((Demo d) => d.title == 'Playground'),
      component: parts.length > 1 ? parts[1] : null,
    );
  }
  return (demo: 0, component: null);
}

/// The gallery: a menu of demos and the selected one, on the widgets layer
/// only, in a light or dark theme.
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key, this.initialDemo = 0, this.initialRoute});

  /// The page shown first, unless [initialRoute] names one.
  final int initialDemo;

  /// A link's route, such as `/playground/chart`, that picks the first page.
  final String? initialRoute;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late final ({int demo, String? component})? _route =
      widget.initialRoute == null ? null : parseRoute(widget.initialRoute!);
  late int _selected = _route?.demo ?? widget.initialDemo;
  Brightness? _brightness;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Lumaviz gallery',
    color: GalleryColors.light.accent,
    debugShowCheckedModeBanner: false,
    builder: (BuildContext context, Widget? _) {
      final GalleryColors colors = GalleryColors.of(
        _brightness ?? MediaQuery.platformBrightnessOf(context),
      );
      return GalleryTheme(
        colors: colors,
        child: LvTheme(
          data: colors.components,
          child: DefaultTextStyle(
            style: TextStyle(fontSize: 14, color: colors.text),
            child: ColoredBox(
              color: colors.background,
              child: SafeArea(
                child: PlaygroundRoute(
                  slug: _route?.component,
                  child: _Shell(
                    selected: _selected,
                    onSelect: (int i) => setState(() => _selected = i),
                    onToggleTheme: () => setState(
                      () => _brightness = colors.brightness == Brightness.dark
                          ? Brightness.light
                          : Brightness.dark,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Shell extends StatelessWidget {
  const _Shell({
    required this.selected,
    required this.onSelect,
    required this.onToggleTheme,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final Demo demo = demos[selected];
    final Widget page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Semantics(
            header: true,
            child: Text(
              demo.title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(demo.summary, style: TextStyle(color: colors.muted)),
        ),
        Expanded(
          child: KeyedSubtree(
            key: ValueKey<int>(selected),
            child: demo.builder(context),
          ),
        ),
      ],
    );
    final List<Widget> items = <Widget>[
      for (int i = 0; i < demos.length; i++)
        GalleryButton(
          label: demos[i].title,
          selected: i == selected,
          onPressed: () => onSelect(i),
        ),
    ];
    final Widget themeButton = GalleryButton(
      label: colors.brightness == Brightness.dark
          ? 'Light theme'
          : 'Dark theme',
      onPressed: onToggleTheme,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                width: 220,
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: BorderDirectional(
                    end: BorderSide(color: colors.border),
                  ),
                ),
                child: FocusTraversalGroup(
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                        child: Text(
                          'Lumaviz',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: colors.accent,
                          ),
                        ),
                      ),
                      for (final Widget item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: item,
                        ),
                      const SizedBox(height: 12),
                      themeButton,
                    ],
                  ),
                ),
              ),
              Expanded(child: page),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            FocusTraversalGroup(
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(8),
                  children: <Widget>[
                    for (final Widget item in <Widget>[...items, themeButton])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: item,
                      ),
                  ],
                ),
              ),
            ),
            Expanded(child: page),
          ],
        );
      },
    );
  }
}
