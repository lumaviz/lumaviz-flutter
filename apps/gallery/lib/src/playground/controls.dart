import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

import '../theme.dart';
import '../widgets.dart';

/// The playground's monospace font, bundled with the gallery (OFL 1.1).
const String monoFont = 'RobotoMono';

/// A titled group of controls.
class KnobSection extends StatelessWidget {
  /// A group headed [title].
  const KnobSection({super.key, required this.title, required this.children});

  /// The heading.
  final String title;

  /// The controls.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: colors.muted,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final Widget child in children)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: child),
        ],
      ),
    );
  }
}

/// A control's label, with its value on the right.
class _KnobLabel extends StatelessWidget {
  const _KnobLabel(this.label, [this.value]);

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: colors.text),
            ),
          ),
          if (value != null)
            Text(
              value!,
              style: TextStyle(
                fontSize: 12,
                fontFamily: monoFont,
                color: colors.muted,
              ),
            ),
        ],
      ),
    );
  }
}

/// One of a few options, as a row of buttons.
class ChoiceKnob<T> extends StatelessWidget {
  /// A choice between [options], keyed by value, labelled by their strings.
  const ChoiceKnob({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  /// What the choice is about.
  final String label;

  /// The chosen value.
  final T value;

  /// The values and their labels, in order.
  final Map<T, String> options;

  /// Called with the value picked.
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      _KnobLabel(label),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final MapEntry<T, String> option in options.entries)
            GalleryButton(
              label: option.value,
              selected: option.key == value,
              onPressed: () => onChanged(option.key),
            ),
        ],
      ),
    ],
  );
}

/// An on and off switch, drawn on the widgets layer. It takes focus, and
/// Enter or Space flip it, as a tap does.
class ToggleKnob extends StatelessWidget {
  /// A switch labelled [label].
  const ToggleKnob({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  /// What the switch turns on.
  final String label;

  /// Whether it's on.
  final bool value;

  /// Called with the new state.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    void flip() => onChanged(!value);
    return Semantics(
      toggled: value,
      label: label,
      excludeSemantics: true,
      onTap: flip,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent _) {
              flip();
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (ButtonActivateIntent _) {
              flip();
              return null;
            },
          ),
        },
        child: Builder(
          builder: (BuildContext context) {
            final bool focused = Focus.of(context).hasFocus;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: flip,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(fontSize: 13, color: colors.text),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 36,
                    height: 20,
                    padding: const EdgeInsets.all(2),
                    alignment: value
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: value ? colors.accent : colors.border,
                      borderRadius: BorderRadius.circular(10),
                      border: focused
                          ? Border.all(color: colors.text, width: 2)
                          : null,
                    ),
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A slider: an [LvLinearGauge] with a draggable marker, so it takes drags,
/// taps, the arrow keys and screen reader increase and decrease.
class SliderKnob extends StatelessWidget {
  /// A slider from [min] to [max], snapping to [step].
  const SliderKnob({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step,
    this.format,
  });

  /// What the slider sets.
  final String label;

  /// The value.
  final double value;

  /// The lowest value.
  final double min;

  /// The highest value.
  final double max;

  /// The value steps; null for any value.
  final double? step;

  /// How the value reads; whole numbers or two decimals by default.
  final String Function(double value)? format;

  /// Called with the new value.
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final double v = value.clamp(min, max);
    final String text =
        format?.call(v) ??
        (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _KnobLabel(label, text),
        LvLinearGauge(
          semanticLabel: label,
          animationDuration: Duration.zero,
          axes: <LvLinearAxis>[
            LvLinearAxis(
              min: min,
              max: max,
              showTicks: false,
              showLabels: false,
              lineColor: colors.border,
              lineWidth: 4,
            ),
          ],
          pointers: <LvPointer>[
            LvGaugeBar(value: v, thickness: 4, color: colors.accent),
            LvGaugeMarker(
              value: v,
              size: 14,
              color: colors.accent,
              draggable: true,
              step: step,
              semanticLabel: label,
              onChanged: onChanged,
            ),
          ],
        ),
      ],
    );
  }
}

/// A colour: the theme's own, or one of [options].
class ColorKnob extends StatelessWidget {
  /// A colour choice; null [value] is the theme's colour.
  const ColorKnob({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  /// What the colour is for.
  final String label;

  /// The colour, or null for the theme's.
  final Color? value;

  /// The colours offered.
  final List<Color> options;

  /// Called with the colour picked, or null for the theme's.
  final ValueChanged<Color?> onChanged;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    Widget swatch(Color color) {
      final bool selected = color == value;
      return Semantics(
        button: true,
        selected: selected,
        label: '$label ${hexColor(color)}',
        excludeSemantics: true,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (ActivateIntent _) {
                onChanged(color);
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (ButtonActivateIntent _) {
                onChanged(color);
                return null;
              },
            ),
          },
          child: Builder(
            builder: (BuildContext context) {
              final bool focused = Focus.of(context).hasFocus;
              return GestureDetector(
                onTap: () => onChanged(color),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected || focused ? colors.text : colors.border,
                      width: selected || focused ? 2.5 : 1,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _KnobLabel(label, value == null ? 'theme' : hexColor(value!)),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            GalleryButton(
              label: 'Theme',
              selected: value == null,
              onPressed: () => onChanged(null),
            ),
            for (final Color color in options) swatch(color),
          ],
        ),
      ],
    );
  }
}

/// [color] as Dart writes it, `0xAARRGGBB`.
String hexColor(Color color) =>
    '0x${color.toARGB32().toRadixString(16).toUpperCase().padLeft(8, '0')}';

/// Dart code, coloured, with a button that copies it.
class CodeView extends StatefulWidget {
  /// Shows [code].
  const CodeView({
    super.key,
    required this.code,
    this.title = 'Code',
    this.caption = 'Only the options you changed, ready to paste.',
  });

  /// The code.
  final String code;

  /// The heading above it.
  final String title;

  /// A line below the heading.
  final String caption;

  @override
  State<CodeView> createState() => _CodeViewState();
}

class _CodeViewState extends State<CodeView> {
  bool _copied = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) {
      return;
    }
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return DemoPanel(
      title: widget.title,
      caption: widget.caption,
      actions: <Widget>[
        GalleryButton(
          label: _copied ? 'Copied' : 'Copy',
          onPressed: () => unawaited(_copy()),
        ),
      ],
      child: Container(
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(6),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text.rich(
              highlightDart(widget.code, colors),
              style: TextStyle(
                fontFamily: monoFont,
                fontSize: 12.5,
                height: 1.5,
                color: colors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final RegExp _token = RegExp(
  r"(//[^\n]*)|('(?:[^'\\]|\\.)*')|(\b(?:abstract|as|async|await|case|class|const|else|extends|final|for|if|implements|import|in|interface|is|late|new|null|operator|override|return|sealed|static|super|switch|this|true|false|typedef|var|void|while|with)\b)|"
  r'(\b[A-Z]\w*)|(\b\d[\d.]*\b|0x[0-9A-Fa-f]+)',
);

/// [code] split into coloured spans: comments, strings, keywords, types and
/// numbers.
TextSpan highlightDart(String code, GalleryColors colors) {
  final bool dark = colors.brightness == Brightness.dark;
  final Color comment = colors.muted;
  final Color string = dark ? const Color(0xFF7DD3A8) : const Color(0xFF067D4A);
  final Color keyword = dark
      ? const Color(0xFFF0A8D0)
      : const Color(0xFFA3236F);
  final Color type = colors.accent;
  final Color number = dark ? const Color(0xFFF5C26B) : const Color(0xFF9A5A00);
  final List<TextSpan> spans = <TextSpan>[];
  int at = 0;
  for (final RegExpMatch m in _token.allMatches(code)) {
    if (m.start > at) {
      spans.add(TextSpan(text: code.substring(at, m.start)));
    }
    final Color color = m.group(1) != null
        ? comment
        : m.group(2) != null
        ? string
        : m.group(3) != null
        ? keyword
        : m.group(4) != null
        ? type
        : number;
    spans.add(
      TextSpan(
        text: m.group(0),
        style: TextStyle(color: color),
      ),
    );
    at = m.end;
  }
  if (at < code.length) {
    spans.add(TextSpan(text: code.substring(at)));
  }
  return TextSpan(children: spans);
}
