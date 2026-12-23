import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

// The keys a focused LvCartesianChart handles, and the intents they send.
// Directions are the plot's, which is never mirrored: right and up show
// larger values in either text direction.

/// Zooms around the plot's centre by [factor]; above 1 zooms in.
class ChartZoomIntent extends Intent {
  /// Creates a zoom intent.
  const ChartZoomIntent(this.factor);

  /// The zoom factor.
  final double factor;
}

/// Pans by a tenth of the plot per unit of [dx] and [dy]: positive values
/// show larger x and y.
class ChartPanIntent extends Intent {
  /// Creates a pan intent.
  const ChartPanIntent(this.dx, this.dy);

  /// Tenths of the plot's width to move along x.
  final double dx;

  /// Tenths of the plot's height to move along y.
  final double dy;
}

/// Steps the trackball or tooltip [step] points along x; with neither, pans
/// along x instead.
class ChartStepIntent extends Intent {
  /// Creates a step intent.
  const ChartStepIntent(this.step);

  /// Points to step: positive moves to larger x.
  final int step;
}

/// Shows the axes' own ranges again, as `LvChartController.reset` does.
class ChartResetIntent extends Intent {
  /// Creates a reset intent.
  const ChartResetIntent();
}

/// Hides the trackball or tooltip.
class ChartHideIntent extends Intent {
  /// Creates a hide intent.
  const ChartHideIntent();
}

/// How far one arrow key press pans: a tenth of the plot.
const double chartPanStep = 0.1;

/// How much one + or - press zooms.
const double chartZoomStep = 2;

/// The keys a focused chart handles.
const Map<ShortcutActivator, Intent> chartShortcuts =
    <ShortcutActivator, Intent>{
      CharacterActivator('+'): ChartZoomIntent(chartZoomStep),
      CharacterActivator('='): ChartZoomIntent(chartZoomStep),
      SingleActivator(LogicalKeyboardKey.numpadAdd): ChartZoomIntent(
        chartZoomStep,
      ),
      CharacterActivator('-'): ChartZoomIntent(1 / chartZoomStep),
      SingleActivator(LogicalKeyboardKey.numpadSubtract): ChartZoomIntent(
        1 / chartZoomStep,
      ),
      SingleActivator(LogicalKeyboardKey.arrowLeft): ChartStepIntent(-1),
      SingleActivator(LogicalKeyboardKey.arrowRight): ChartStepIntent(1),
      SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true):
          ChartPanIntent(-1, 0),
      SingleActivator(LogicalKeyboardKey.arrowRight, shift: true):
          ChartPanIntent(1, 0),
      SingleActivator(LogicalKeyboardKey.arrowUp): ChartPanIntent(0, 1),
      SingleActivator(LogicalKeyboardKey.arrowDown): ChartPanIntent(0, -1),
      SingleActivator(LogicalKeyboardKey.arrowUp, shift: true): ChartPanIntent(
        0,
        1,
      ),
      SingleActivator(LogicalKeyboardKey.arrowDown, shift: true):
          ChartPanIntent(0, -1),
      SingleActivator(LogicalKeyboardKey.home): ChartResetIntent(),
      CharacterActivator('0'): ChartResetIntent(),
      SingleActivator(LogicalKeyboardKey.escape): ChartHideIntent(),
    };

/// An action that a chart enables only while it can act on its intent, so
/// keys it can't use reach the widgets above it.
class ChartAction<T extends Intent> extends Action<T> {
  /// Creates an action that runs [onInvoke] while [enabled] says so.
  ChartAction({required this.enabled, required this.onInvoke});

  /// Whether the chart can act on an intent now.
  final bool Function(T intent) enabled;

  /// Acts on an intent.
  final void Function(T intent) onInvoke;

  @override
  bool isEnabled(T intent) => enabled(intent);

  @override
  Object? invoke(T intent) {
    onInvoke(intent);
    return null;
  }
}
