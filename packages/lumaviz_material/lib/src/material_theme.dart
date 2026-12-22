import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:material_ui/material_ui.dart';

import 'material_tokens.dart';

/// Gives the Lumaviz components below it tokens that follow the ambient
/// Material [Theme].
///
/// It inserts an [LvTheme] built by [LvMaterialTokens.fromTheme] from
/// [Theme.of], and builds it again whenever that theme changes: switching
/// between light and dark, a new seed colour, or each frame of a
/// [MaterialApp]'s animated theme change.
///
/// To cover a whole app, wrap the navigator in [MaterialApp.builder], which
/// sits below the app's theme:
///
/// ```dart
/// MaterialApp(
///   theme: ThemeData(colorSchemeSeed: Colors.teal),
///   darkTheme: ThemeData(
///     colorSchemeSeed: Colors.teal,
///     brightness: Brightness.dark,
///   ),
///   builder: (BuildContext context, Widget? child) =>
///       LvMaterialTheme(child: child!),
///   home: const Dashboard(),
/// )
/// ```
class LvMaterialTheme extends StatelessWidget {
  /// Creates a theme that follows the ambient Material theme.
  const LvMaterialTheme({super.key, this.adjust, required this.child});

  /// Changes the tokens built from the Material theme before the components
  /// get them, for example a thicker line or a palette of your own.
  ///
  /// It is called with the tokens for the current theme, so a change made
  /// here follows light and dark:
  ///
  /// ```dart
  /// LvMaterialTheme(
  ///   adjust: (LvThemeData tokens) => tokens.copyWith(
  ///     chart: tokens.chart.copyWith(lineWidth: 3),
  ///   ),
  ///   child: chart,
  /// )
  /// ```
  final LvThemeData Function(LvThemeData tokens)? adjust;

  /// The subtree whose Lumaviz components get the tokens.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final LvThemeData tokens = LvMaterialTokens.fromTheme(Theme.of(context));
    return LvTheme(data: adjust?.call(tokens) ?? tokens, child: child);
  }
}
