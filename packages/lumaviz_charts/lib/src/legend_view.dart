import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'interaction.dart';
import 'legend.dart';
import 'series.dart';

/// Lays out an [LvLegend]'s items and hides series through [controller].
class ChartLegend extends StatelessWidget {
  /// Creates the legend for [series].
  const ChartLegend({
    super.key,
    required this.legend,
    required this.series,
    required this.controller,
  });

  /// How the legend looks and behaves.
  final LvLegend legend;

  /// The chart's series.
  final List<LvCartesianSeries> series;

  /// Holds which series are hidden.
  final LvChartController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (BuildContext context, Widget? _) {
      final LvChartThemeData theme = LvTheme.of(context).chart;
      final bool horizontal = legend.position.isHorizontal;
      return Padding(
        padding: horizontal
            ? const EdgeInsets.symmetric(vertical: 4)
            : const EdgeInsets.symmetric(horizontal: 4),
        child: Wrap(
          direction: horizontal ? Axis.horizontal : Axis.vertical,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: horizontal ? 12 : 2,
          runSpacing: horizontal ? 2 : 12,
          children: <Widget>[
            for (int i = 0; i < series.length; i++)
              () {
                final LvLegendItem item = LvLegendItem(
                  seriesIndex: i,
                  series: series[i],
                  color: series[i].color ?? theme.seriesColor(i),
                  hidden: controller.isSeriesHidden(i),
                );
                return _LegendEntry(
                  item: item,
                  onToggle: legend.toggleSeries
                      ? () => controller.toggleSeries(i)
                      : null,
                  focusColor: theme.axisLineColor,
                  child:
                      legend.itemBuilder?.call(context, item) ??
                      LvLegendTile(item: item),
                );
              }(),
          ],
        ),
      );
    },
  );
}

/// An item that taps, focuses and reads as a toggle when it can hide its
/// series.
class _LegendEntry extends StatefulWidget {
  const _LegendEntry({
    required this.item,
    required this.onToggle,
    required this.focusColor,
    required this.child,
  });

  final LvLegendItem item;
  final VoidCallback? onToggle;
  final Color focusColor;
  final Widget child;

  @override
  State<_LegendEntry> createState() => _LegendEntryState();
}

class _LegendEntryState extends State<_LegendEntry> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? onToggle = widget.onToggle;
    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: widget.child,
    );
    if (onToggle == null) return content;
    return MergeSemantics(
      child: Semantics(
        button: true,
        toggled: !widget.item.hidden,
        child: FocusableActionDetector(
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (ActivateIntent intent) {
                onToggle();
                return null;
              },
            ),
            // On the web, Enter sends this one rather than ActivateIntent.
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (ButtonActivateIntent intent) {
                onToggle();
                return null;
              },
            ),
          },
          mouseCursor: SystemMouseCursors.click,
          onShowFocusHighlight: (bool value) =>
              setState(() => _focused = value),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            // The item keeps its own size, centred in an area that a finger
            // can hit.
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: legendTapTarget,
                minHeight: legendTapTarget,
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _focused
                          ? widget.focusColor
                          : const Color(0x00000000),
                    ),
                    borderRadius: const BorderRadius.all(Radius.circular(3)),
                  ),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The smallest width and height of a legend item that toggles its series:
/// the platform's minimum touch target, 48 on Android, 44 on iOS, and
/// elsewhere 24, the WCAG 2.2 minimum target size.
double get legendTapTarget => switch (defaultTargetPlatform) {
  TargetPlatform.android || TargetPlatform.fuchsia => 48,
  TargetPlatform.iOS => 44,
  TargetPlatform.macOS || TargetPlatform.windows || TargetPlatform.linux => 24,
};
