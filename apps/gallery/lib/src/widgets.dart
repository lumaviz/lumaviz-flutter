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

/// A text button built on the widgets layer: it takes focus, and Enter or
/// Space press it, as a tap does.
class GalleryButton extends StatelessWidget {
  const GalleryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.selected = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: FocusableActionDetector(
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent _) {
              onPressed();
              return null;
            },
          ),
          // On the web, Enter sends this one rather than ActivateIntent.
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (ButtonActivateIntent _) {
              onPressed();
              return null;
            },
          ),
        },
        mouseCursor: SystemMouseCursors.click,
        child: Builder(
          builder: (BuildContext context) {
            final bool focused = Focus.of(context).hasFocus;
            return GestureDetector(
              onTap: onPressed,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: selected ? colors.selection : null,
                  border: Border.all(
                    color: focused ? colors.accent : colors.border,
                    width: focused ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  label,
                  style: TextStyle(fontSize: 13, color: colors.text),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Lays [children] out in a grid of panels: two columns when there is room,
/// one otherwise, each panel [height] tall.
class PanelGrid extends StatelessWidget {
  const PanelGrid({super.key, required this.children, this.height = 320});

  final List<Widget> children;
  final double height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final int columns = constraints.maxWidth >= 900 ? 2 : 1;
      final List<Widget> rows = <Widget>[];
      for (int i = 0; i < children.length; i += columns) {
        rows.add(
          SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int c = 0; c < columns; c++) ...<Widget>[
                  if (c > 0) const SizedBox(width: 12),
                  Expanded(
                    child: i + c < children.length
                        ? children[i + c]
                        : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: rows.length,
        separatorBuilder: (BuildContext context, int _) =>
            const SizedBox(height: 12),
        itemBuilder: (BuildContext context, int i) => rows[i],
      );
    },
  );
}
