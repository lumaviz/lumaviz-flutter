import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'theme.dart';

/// Gives the gallery's colours to the widgets below it.
class GalleryTheme extends InheritedWidget {
  const GalleryTheme({super.key, required this.colors, required super.child});

  final GalleryColors colors;

  static GalleryColors of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GalleryTheme>()?.colors ??
      GalleryColors.light;

  @override
  bool updateShouldNotify(GalleryTheme oldWidget) => colors != oldWidget.colors;
}

/// A titled, bordered box around one example.
class DemoPanel extends StatelessWidget {
  const DemoPanel({
    super.key,
    required this.title,
    required this.child,
    this.caption,
    this.actions = const <Widget>[],
  });

  final String title;
  final String? caption;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                ),
              ),
              ...actions,
            ],
          ),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                caption!,
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Something to press, built on the widgets layer: it takes focus, and Enter
/// or Space press it, as a tap does. [builder] draws it, [active] while the
/// pointer is over it or it has the focus.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.label,
    required this.onPressed,
    required this.builder,
    this.selected = false,
    this.radius = 6,
  });

  /// What screen readers say, in place of the texts inside.
  final String label;
  final VoidCallback onPressed;
  final Widget Function(BuildContext context, bool active) builder;
  final bool selected;

  /// The corners of the ring that shows the keyboard's focus.
  final double radius;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hovered = false;
  bool _focused = false;

  Object? _press(Intent _) {
    widget.onPressed();
    return null;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: widget.selected,
    label: widget.label,
    excludeSemantics: true,
    onTap: widget.onPressed,
    child: FocusableActionDetector(
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: _press),
        // On the web, Enter sends this one rather than ActivateIntent.
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: _press,
        ),
      },
      mouseCursor: SystemMouseCursors.click,
      onShowHoverHighlight: (bool on) => setState(() => _hovered = on),
      onShowFocusHighlight: (bool on) => setState(() => _focused = on),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: _focused
                ? Border.all(color: GalleryTheme.of(context).accent, width: 2)
                : null,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
          child: widget.builder(context, _hovered || _focused),
        ),
      ),
    ),
  );
}

/// A text button.
class GalleryButton extends StatelessWidget {
  const GalleryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.filled = false,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback onPressed;
  final bool selected;

  /// Whether it is the main button on its page.
  final bool filled;

  /// What screen readers say, when [label] is too short for them.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Pressable(
      label: semanticLabel ?? label,
      selected: selected,
      onPressed: onPressed,
      builder: (BuildContext context, bool active) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: filled
              ? colors.accent
              : selected
              ? colors.selection
              : colors.surface,
          border: Border.all(
            color: active || filled || selected ? colors.accent : colors.border,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            height: 1.2,
            fontWeight: filled ? FontWeight.w600 : FontWeight.w400,
            color: filled ? colors.surface : colors.text,
          ),
        ),
      ),
    );
  }
}

/// A title and a line about it.
class PageHeading extends StatelessWidget {
  const PageHeading({
    super.key,
    required this.title,
    required this.summary,
    this.size = 24,
  });

  final String title;
  final String summary;
  final double size;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              fontSize: size,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
        ),
        if (summary.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Text(summary, style: TextStyle(color: colors.muted)),
        ],
      ],
    );
  }
}

/// The logo, an L of lit squares in a grid of nine, as in `brand/lumaviz-mark.svg`.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 1024)
      ..drawRRect(
        RRect.fromLTRBR(0, 0, 1024, 1024, const Radius.circular(200)),
        Paint()..color = const Color(0xFF0E1232),
      );
    final Paint lit = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(220, 160),
        const Offset(860, 860),
        const <Color>[
          Color(0xFF2EE6F2),
          Color(0xFF7C83FF),
          Color(0xFFE46CF0),
          Color(0xFFFFB13D),
        ],
        const <double>[0, 0.42, 0.72, 1],
      );
    for (int row = 0; row < 3; row++) {
      for (int column = 0; column < 3; column++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(168 + column * 244, 168 + row * 244, 200, 200),
            const Radius.circular(44),
          ),
          column == 0 || row == 2
              ? lit
              : (Paint()..color = const Color(0x1AFFFFFF)),
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}

/// A one-line text field on the widgets layer, for searches.
class SearchBox extends StatelessWidget {
  const SearchBox({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// What the field shows while it is empty.
  final String hint;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Semantics(
      textField: true,
      label: 'Search',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Stack(
          children: <Widget>[
            ListenableBuilder(
              listenable: controller,
              builder: (BuildContext context, Widget? _) =>
                  controller.text.isEmpty
                  ? Text(
                      hint,
                      style: TextStyle(fontSize: 13, color: colors.muted),
                    )
                  : const SizedBox.shrink(),
            ),
            EditableText(
              controller: controller,
              focusNode: focusNode,
              style: TextStyle(fontSize: 13, color: colors.text),
              cursorColor: colors.accent,
              backgroundCursorColor: colors.muted,
              selectionColor: colors.selection,
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}
