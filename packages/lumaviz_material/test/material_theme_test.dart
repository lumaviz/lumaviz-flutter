import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_material/lumaviz_material.dart';
import 'package:material_ui/material_ui.dart';

/// Records the Material theme and the Lumaviz tokens it sees.
class Probe extends StatelessWidget {
  const Probe({super.key});

  static ThemeData? material;
  static LvThemeData? tokens;
  static int builds = 0;

  @override
  Widget build(BuildContext context) {
    material = Theme.of(context);
    tokens = LvTheme.of(context);
    builds++;
    return const SizedBox.shrink();
  }
}

void main() {
  final ThemeData light = ThemeData(colorSchemeSeed: Colors.teal);
  final ThemeData dark = ThemeData(
    colorSchemeSeed: Colors.teal,
    brightness: Brightness.dark,
  );

  setUp(() => Probe.builds = 0);

  testWidgets('provides tokens built from the ambient theme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      Theme(
        data: light,
        child: const LvMaterialTheme(child: Probe()),
      ),
    );
    expect(Probe.tokens, LvMaterialTokens.fromTheme(Probe.material!));
    expect(Probe.tokens, isNot(LvThemeData.fallback));
    expect(Probe.tokens!.chart.palette.first, light.colorScheme.primary);
  });

  testWidgets('follows a theme change', (WidgetTester tester) async {
    Widget app(ThemeData theme) => Theme(
      data: theme,
      child: const LvMaterialTheme(child: Probe()),
    );
    await tester.pumpWidget(app(light));
    final LvThemeData before = Probe.tokens!;

    await tester.pumpWidget(app(dark));
    expect(Probe.tokens, isNot(before));
    expect(Probe.tokens, LvMaterialTokens.fromTheme(Probe.material!));
    expect(Probe.tokens!.chart.palette.first, dark.colorScheme.primary);
  });

  testWidgets('does not notify components when the tokens stay the same', (
    WidgetTester tester,
  ) async {
    Widget app(Key key) => Theme(
      data: light,
      child: LvMaterialTheme(key: key, child: const Probe()),
    );
    await tester.pumpWidget(app(const ValueKey<int>(1)));
    // A new LvMaterialTheme widget with equal tokens: the const Probe
    // below rebuilds only if LvTheme notifies it.
    await tester.pumpWidget(app(const ValueKey<int>(1)));
    expect(Probe.builds, 1);
  });

  testWidgets('follows MaterialApp light and dark, animating between them', (
    WidgetTester tester,
  ) async {
    Widget app(ThemeMode mode) => MaterialApp(
      theme: light,
      darkTheme: dark,
      themeMode: mode,
      builder: (BuildContext context, Widget? child) =>
          LvMaterialTheme(child: child!),
      home: const Probe(),
    );
    await tester.pumpWidget(app(ThemeMode.light));
    final LvThemeData start = Probe.tokens!;
    expect(start.chart.palette.first, light.colorScheme.primary);

    await tester.pumpWidget(app(ThemeMode.dark));
    await tester.pump(const Duration(milliseconds: 100));
    final LvThemeData middle = Probe.tokens!;
    await tester.pumpAndSettle();
    final LvThemeData end = Probe.tokens!;

    expect(end.chart.palette.first, dark.colorScheme.primary);
    expect(end.gauge.pointerColor, dark.colorScheme.onSurface);
    expect(middle, isNot(start));
    expect(middle, isNot(end));
  });

  testWidgets('adjust changes the tokens and still follows the theme', (
    WidgetTester tester,
  ) async {
    Widget app(ThemeData theme) => Theme(
      data: theme,
      child: LvMaterialTheme(
        adjust: (LvThemeData tokens) =>
            tokens.copyWith(chart: tokens.chart.copyWith(lineWidth: 5)),
        child: const Probe(),
      ),
    );
    await tester.pumpWidget(app(light));
    expect(Probe.tokens!.chart.lineWidth, 5);
    expect(Probe.tokens!.chart.axisLineColor, light.colorScheme.outline);

    await tester.pumpWidget(app(dark));
    expect(Probe.tokens!.chart.lineWidth, 5);
    expect(Probe.tokens!.chart.axisLineColor, dark.colorScheme.outline);
    expect(
      Probe.tokens!.gauge,
      LvMaterialTokens.fromTheme(Probe.material!).gauge,
    );
  });
}
