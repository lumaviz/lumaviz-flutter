import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_cupertino/lumaviz_cupertino.dart';

/// Records the Lumaviz tokens it sees.
class Probe extends StatelessWidget {
  const Probe({super.key});

  static LvThemeData? tokens;

  @override
  Widget build(BuildContext context) {
    tokens = LvTheme.of(context);
    return const SizedBox.shrink();
  }
}

Widget host({
  Brightness platform = Brightness.light,
  bool highContrast = false,
  CupertinoThemeData theme = const CupertinoThemeData(),
  LvThemeData Function(LvThemeData)? adjust,
}) => MediaQuery(
  data: MediaQueryData(
    platformBrightness: platform,
    highContrast: highContrast,
  ),
  child: CupertinoTheme(
    data: theme,
    child: LvCupertinoTheme(adjust: adjust, child: const Probe()),
  ),
);

void main() {
  const CupertinoThemeData plain = CupertinoThemeData();

  testWidgets('provides tokens for the ambient theme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    expect(
      Probe.tokens,
      LvCupertinoTokens.fromTheme(plain, brightness: Brightness.light),
    );
    expect(Probe.tokens!.chart.palette.first, CupertinoColors.systemBlue.color);
  });

  testWidgets('follows the platform brightness', (WidgetTester tester) async {
    await tester.pumpWidget(host(platform: Brightness.dark));
    expect(
      Probe.tokens,
      LvCupertinoTokens.fromTheme(plain, brightness: Brightness.dark),
    );

    await tester.pumpWidget(host());
    expect(
      Probe.tokens,
      LvCupertinoTokens.fromTheme(plain, brightness: Brightness.light),
    );
  });

  testWidgets('a theme brightness wins over the platform', (
    WidgetTester tester,
  ) async {
    const CupertinoThemeData dark = CupertinoThemeData(
      brightness: Brightness.dark,
    );
    await tester.pumpWidget(host(theme: dark));
    expect(
      Probe.tokens,
      LvCupertinoTokens.fromTheme(plain, brightness: Brightness.dark),
    );
  });

  testWidgets('uses increased-contrast colours when asked', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(highContrast: true));
    expect(
      Probe.tokens!.chart.palette.first,
      CupertinoColors.systemBlue.highContrastColor,
    );
    expect(
      Probe.tokens,
      LvCupertinoTokens.fromTheme(plain, highContrast: true),
    );
  });

  testWidgets('follows a new primary colour', (WidgetTester tester) async {
    await tester.pumpWidget(host());
    await tester.pumpWidget(
      host(
        theme: const CupertinoThemeData(
          primaryColor: CupertinoColors.systemIndigo,
        ),
        platform: Brightness.dark,
      ),
    );
    expect(
      Probe.tokens!.chart.palette.first,
      CupertinoColors.systemIndigo.darkColor,
    );
    expect(
      Probe.tokens!.gauge.barColor,
      CupertinoColors.systemIndigo.darkColor,
    );
  });

  testWidgets('works under CupertinoApp.builder', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        theme: const CupertinoThemeData(brightness: Brightness.dark),
        builder: (BuildContext context, Widget? child) =>
            LvCupertinoTheme(child: child!),
        home: const Probe(),
      ),
    );
    expect(
      Probe.tokens,
      LvCupertinoTokens.fromTheme(plain, brightness: Brightness.dark),
    );
  });

  testWidgets('adjust changes the tokens and still follows brightness', (
    WidgetTester tester,
  ) async {
    LvThemeData thicker(LvThemeData tokens) =>
        tokens.copyWith(gauge: tokens.gauge.copyWith(axisLineWidth: 12));

    await tester.pumpWidget(host(adjust: thicker));
    expect(Probe.tokens!.gauge.axisLineWidth, 12);
    expect(Probe.tokens!.gauge.pointerColor, CupertinoColors.label.color);

    await tester.pumpWidget(host(adjust: thicker, platform: Brightness.dark));
    expect(Probe.tokens!.gauge.axisLineWidth, 12);
    expect(Probe.tokens!.gauge.pointerColor, CupertinoColors.label.darkColor);
  });
}
