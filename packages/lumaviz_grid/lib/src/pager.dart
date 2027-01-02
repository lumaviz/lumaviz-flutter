part of 'data_grid.dart';

/// The text an [LvGridPager] shows between its buttons, for the [page]
/// shown, counted from 0, of [pageCount].
typedef LvGridPagerLabel = String Function(int page, int pageCount);

/// Turns the pages of the grid that [controller] drives: buttons to the
/// first, previous, next and last page, around the page shown, as
/// "Page 3 of 20".
///
/// ![A page of orders with a pager below](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-pages.webp)
///
/// Pages come from [LvGridController.pageSize]; without one there is a
/// single page, and the buttons do nothing. Place the pager where the app
/// wants it, such as under the grid or in a toolbar: it is [height] tall,
/// on the theme's header colour, with its buttons at the end.
///
/// Each button is a focusable control: Enter or Space presses it, and
/// screen readers hear what it does and whether it can. A button stays
/// focusable when it can't go further, so focus doesn't jump away on the
/// last page. The page shown is a live region, so screen readers hear it
/// change.
///
/// Colours and text come from [LvGridThemeData], through the nearest
/// [LvTheme].
///
/// ```dart
/// Column(
///   children: <Widget>[
///     Expanded(
///       child: LvDataGrid<Order>(
///         rows: orders,
///         columns: columns,
///         controller: controller, // with a pageSize
///       ),
///     ),
///     LvGridPager(controller: controller),
///   ],
/// )
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/grid/pages-and-csv/).
class LvGridPager extends StatelessWidget {
  /// A pager for the grid that [controller] drives.
  const LvGridPager({
    super.key,
    required this.controller,
    this.label,
    this.height = 44,
  });

  /// The controller of the grid whose pages this turns.
  final LvGridController controller;

  /// The text between the buttons, in place of "Page 3 of 20".
  final LvGridPagerLabel? label;

  /// How tall the pager is; each button is as wide.
  final double height;

  static String _label(int page, int pageCount) =>
      'Page ${page + 1} of $pageCount';

  @override
  Widget build(BuildContext context) {
    final LvGridThemeData theme = LvTheme.of(context).grid;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        controller,
        controller.pageCount,
      ]),
      builder: (BuildContext context, Widget? _) {
        final int count = controller.pageCount.value;
        final int page = math.min(controller.page, count - 1);
        final bool back = page > 0;
        final bool on = page < count - 1;
        Widget button(_PagerStep step, bool enabled, VoidCallback go) =>
            _PagerButton(
              step: step,
              enabled: enabled,
              onPressed: go,
              size: height,
              theme: theme,
            );
        return DecoratedBox(
          decoration: BoxDecoration(color: theme.headerColor),
          child: SizedBox(
            height: height,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                button(_PagerStep.first, back, controller.firstPage),
                button(_PagerStep.previous, back, controller.previousPage),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        (label ?? _label)(page, count),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.headerTextStyle,
                      ),
                    ),
                  ),
                ),
                button(_PagerStep.next, on, controller.nextPage),
                button(_PagerStep.last, on, controller.lastPage),
              ],
            ),
          ),
        );
      },
    );
  }
}

enum _PagerStep {
  first('First page'),
  previous('Previous page'),
  next('Next page'),
  last('Last page');

  const _PagerStep(this.label);

  final String label;

  /// Whether the step goes toward the first page.
  bool get back => this == first || this == previous;

  /// Whether the step goes all the way.
  bool get end => this == first || this == last;
}

class _PagerButton extends StatefulWidget {
  const _PagerButton({
    required this.step,
    required this.enabled,
    required this.onPressed,
    required this.size,
    required this.theme,
  });

  final _PagerStep step;
  final bool enabled;
  final VoidCallback onPressed;
  final double size;
  final LvGridThemeData theme;

  @override
  State<_PagerButton> createState() => _PagerButtonState();
}

class _PagerButtonState extends State<_PagerButton> {
  bool _highlight = false;

  void _press() {
    if (widget.enabled) widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final LvGridThemeData theme = widget.theme;
    final Color ink = theme.headerTextStyle.color ?? const Color(0xFF111827);
    // The button's semantics merge with its focus node's, so screen readers
    // hear that it has focus too.
    return FocusableActionDetector(
      mouseCursor: widget.enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (ActivateIntent _) {
            _press();
            return null;
          },
        ),
      },
      onShowFocusHighlight: (bool shown) {
        if (shown != _highlight) setState(() => _highlight = shown);
      },
      child: Semantics(
        button: true,
        enabled: widget.enabled,
        label: widget.step.label,
        onTap: widget.enabled ? _press : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _press,
          child: SizedBox.square(
            dimension: widget.size,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: _highlight
                    ? Border.all(color: theme.focusColor, width: 2)
                    : null,
                borderRadius: const BorderRadius.all(Radius.circular(4)),
              ),
              child: CustomPaint(
                painter: _ChevronPainter(
                  step: widget.step,
                  // Like a disabled control elsewhere: the same ink, faded.
                  color: widget.enabled
                      ? ink
                      : ink.withValues(alpha: ink.a * 0.38),
                  rtl: Directionality.of(context) == TextDirection.rtl,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A chevron for a pager step, with a bar for the first and last page,
/// pointing the way the step goes in the reading direction.
class _ChevronPainter extends CustomPainter {
  const _ChevronPainter({
    required this.step,
    required this.color,
    required this.rtl,
  });

  final _PagerStep step;
  final Color color;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final double a = size.shortestSide * 0.12;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      // Drawn pointing right, then turned to point left when it goes back
      // in left-to-right text, or forward in right-to-left text.
      ..scale(step.back != rtl ? -1 : 1, 1);
    if (step.end) canvas.translate(-a * 0.4, 0);
    canvas.drawPath(
      Path()
        ..moveTo(-a * 0.5, -a)
        ..lineTo(a * 0.5, 0)
        ..lineTo(-a * 0.5, a),
      stroke,
    );
    if (step.end) {
      canvas.drawLine(Offset(a * 1.2, -a), Offset(a * 1.2, a), stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChevronPainter old) =>
      old.step != step || old.color != color || old.rtl != rtl;
}
