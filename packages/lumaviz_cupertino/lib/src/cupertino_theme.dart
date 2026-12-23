import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'cupertino_tokens.dart';

/// Gives the Lumaviz components below it tokens that follow the ambient
/// [CupertinoTheme] and Apple's system colours.
///
/// It inserts an [LvTheme] built by [LvCupertinoTokens.fromTheme] from
/// [CupertinoTheme.of], at the brightness from [CupertinoTheme.brightnessOf]
/// and with increased-contrast colours when [MediaQuery.highContrastOf] is
/// on. It builds the tokens again whenever any of these change, so charts
/// and gauges switch with the system's light and dark appearance.
///
/// To cover a whole app, wrap the navigator in [CupertinoApp.builder], which
/// sits below the app's theme:
///
/// ```dart
/// CupertinoApp(
///   theme: const CupertinoThemeData(primaryColor: CupertinoColors.systemIndigo),
///   builder: (BuildContext context, Widget? child) =>
///       LvCupertinoTheme(child: child!),
///   home: const Dashboard(),
/// )
/// ```
class LvCupertinoTheme extends StatelessWidget {
  /// Creates a theme that follows the ambient Cupertino theme.
  const LvCupertinoTheme({super.key, this.adjust, required this.child});

  /// Changes the tokens built from the Cupertino theme before the components
  /// get them, for example a thicker line or a palette of your own.
  ///
  /// It is called with the tokens for the current theme and brightness, so a
  /// change made here follows light and dark:
  ///
  /// ```dart
  /// LvCupertinoTheme(
  ///   adjust: (LvThemeData tokens) => tokens.copyWith(
  ///     gauge: tokens.gauge.copyWith(axisLineWidth: 12),
  ///   ),
  ///   child: gauge,
  /// )
  /// ```
  final LvThemeData Function(LvThemeData tokens)? adjust;

  /// The subtree whose Lumaviz components get the tokens.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final LvThemeData tokens = LvCupertinoTokens.fromTheme(
      CupertinoTheme.of(context),
      brightness: CupertinoTheme.maybeBrightnessOf(context) ?? Brightness.light,
      highContrast: MediaQuery.maybeHighContrastOf(context) ?? false,
    );
    return LvTheme(data: adjust?.call(tokens) ?? tokens, child: child);
  }
}
