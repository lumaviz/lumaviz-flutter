import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'catalog.dart';
import 'home.dart';
import 'playground/playground.dart';
import 'router.dart';
import 'sample_page.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// The gallery: a home page, a page for every sample with its code, whole
/// screens, and the playground, on the widgets layer only, in a light or
/// dark theme.
///
/// | Address | Shows |
/// | --- | --- |
/// | `/` | The home page |
/// | `/charts/line` | A sample |
/// | `/embed/charts/line?theme=dark` | Only the sample, for the docs site |
/// | `/playground/radial-gauge` | The playground, on a component |
/// | `/grid` | The grid over a million rows, for older links |
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key, this.initialRoute = '/'});

  /// The page shown first.
  final String initialRoute;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late final Uri _first = Uri.parse(widget.initialRoute);
  late final GalleryRouter _router = GalleryRouter(_first, _build);
  late final PlatformRouteInformationProvider _addresses =
      PlatformRouteInformationProvider(
        initialRouteInformation: RouteInformation(uri: _first),
      );
  Brightness? _brightness;

  @override
  void dispose() {
    _router.dispose();
    _addresses.dispose();
    super.dispose();
  }

  Widget _build(BuildContext context, Uri location) {
    final bool embedded = location.path.startsWith('/embed/');
    final Brightness brightness = switch (location.queryParameters['theme']) {
      'dark' => Brightness.dark,
      'light' => Brightness.light,
      _ => _brightness ?? MediaQuery.platformBrightnessOf(context),
    };
    final GalleryColors colors = GalleryColors.of(brightness);
    return GalleryNavigation(
      go: _router.go,
      child: GalleryTheme(
        colors: colors,
        child: LvTheme(
          data: colors.components,
          child: DefaultTextStyle(
            style: TextStyle(fontSize: 14, height: 1.4, color: colors.text),
            child: ColoredBox(
              color: embedded ? colors.surface : colors.background,
              child: SafeArea(
                // The grid's editors show their messages in an overlay.
                child: Overlay.wrap(
                  child: embedded
                      ? _embed(location)
                      : Shell(
                          path: location.path,
                          onToggleTheme: () => setState(
                            () => _brightness = brightness == Brightness.dark
                                ? Brightness.light
                                : Brightness.dark,
                          ),
                          child: _page(location),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _embed(Uri location) {
    final Sample? sample = sampleAt(location.path.substring('/embed'.length));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: sample == null
          ? const Center(child: Text('There is no such sample.'))
          : Builder(builder: sample.builder),
    );
  }

  Widget _page(Uri location) {
    final List<String> parts = location.pathSegments;
    if (parts.isNotEmpty && parts.first == 'playground') {
      return PlaygroundRoute(
        slug: parts.length > 1 ? parts[1] : null,
        child: PlaygroundPage(key: ValueKey<String>(location.path)),
      );
    }
    final Sample? sample = sampleAt(
      location.path == '/grid' ? '/grid/million' : location.path,
    );
    if (sample != null) {
      return SamplePage(key: ValueKey<String>(sample.id), sample: sample);
    }
    return const HomePage();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp.router(
    title: 'Lumaviz gallery',
    color: GalleryColors.light.accent,
    debugShowCheckedModeBanner: false,
    routerDelegate: _router,
    routeInformationParser: const UriParser(),
    routeInformationProvider: _addresses,
    backButtonDispatcher: RootBackButtonDispatcher(),
  );
}

/// The playground, under its heading.
class PlaygroundPage extends StatelessWidget {
  const PlaygroundPage({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Padding(
        padding: EdgeInsets.fromLTRB(24, 20, 24, 0),
        child: PageHeading(
          title: 'Playground',
          summary:
              'Every option of every component, live, with the code to copy.',
        ),
      ),
      Expanded(child: PlaygroundDemo()),
    ],
  );
}
