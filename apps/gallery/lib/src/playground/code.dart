// A small builder for the Dart code the playground shows: calls, lists and
// literals that print as `dart format` would lay them out, with `const`
// where every part is constant.

/// A piece of Dart code: an expression the playground prints.
sealed class Code {
  const Code();

  /// Whether the expression can be constant.
  bool get isConst;
}

/// Code written out as it is: a literal, an enum value, a variable or a
/// closure.
final class Lit extends Code {
  /// [text] as it is; [isConst] says whether it can sit in a constant.
  const Lit(this.text, {this.isConst = true});

  /// A variable or other value that isn't constant.
  const Lit.variable(this.text) : isConst = false;

  /// A number, without a trailing `.0`, rounded to two decimals.
  factory Lit.number(double value) {
    if (value == value.roundToDouble() && value.abs() < 1e15) {
      return Lit(value.toInt().toString());
    }
    String text = value.toStringAsFixed(2);
    while (text.endsWith('0')) {
      text = text.substring(0, text.length - 1);
    }
    return Lit(text);
  }

  /// A string literal in single quotes.
  factory Lit.string(String value) =>
      Lit("'${value.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'");

  /// The text.
  final String text;

  @override
  final bool isConst;
}

/// A constructor or function call, with positional and named arguments.
/// Named arguments whose value is null are left out.
final class Call extends Code {
  /// A call to [name]. [constructor] says whether `const` may go before it.
  const Call(
    this.name, {
    this.positional = const <Code>[],
    this.named = const <String, Code?>{},
    this.constructor = true,
  });

  /// What is called, such as `LvLineSeries` or `LvTheme.of`.
  final String name;

  /// The positional arguments.
  final List<Code> positional;

  /// The named arguments, in order; null values are left out.
  final Map<String, Code?> named;

  /// Whether this is a constructor that can be constant.
  final bool constructor;

  @override
  bool get isConst =>
      constructor &&
      positional.every((Code c) => c.isConst) &&
      named.values.every((Code? c) => c == null || c.isConst);
}

/// A list literal of [type].
final class ListOf extends Code {
  /// A `<type>[...]` literal.
  const ListOf(this.type, this.items);

  /// The element type.
  final String type;

  /// The elements.
  final List<Code> items;

  @override
  bool get isConst => items.every((Code c) => c.isConst);
}

/// The width `dart format` keeps lines within.
const int _width = 80;

/// Prints [code] at [indent] spaces, with `const` on the outermost constant
/// expressions only.
String printCode(Code code, {int indent = 0}) =>
    _print(code, indent, indent, inConst: false);

// [indent] is the line's indentation; [lead] the column the expression
// starts at, after any `name: ` before it.
String _print(Code code, int indent, int lead, {required bool inConst}) {
  switch (code) {
    case Lit():
      return code.text;
    case Call():
      final bool makeConst = !inConst && code.isConst;
      final bool childConst = inConst || makeConst;
      final int inner = indent + 2;
      final List<String> parts = <String>[
        for (final Code c in code.positional)
          _print(c, inner, inner, inConst: childConst),
        for (final MapEntry<String, Code?> e in code.named.entries)
          if (e.value != null)
            '${e.key}: ${_print(e.value!, inner, inner + e.key.length + 2, inConst: childConst)}',
      ];
      final String head = '${makeConst ? 'const ' : ''}${code.name}(';
      return _wrap(head, parts, ')', indent, lead);
    case ListOf():
      final bool makeConst = !inConst && code.isConst && code.items.isNotEmpty;
      final bool childConst = inConst || makeConst;
      final int inner = indent + 2;
      final List<String> parts = <String>[
        for (final Code c in code.items)
          _print(c, inner, inner, inConst: childConst),
      ];
      final String head = '${makeConst ? 'const ' : ''}<${code.type}>[';
      return _wrap(head, parts, ']', indent, lead);
  }
}

String _wrap(
  String head,
  List<String> parts,
  String close,
  int indent,
  int lead,
) {
  if (parts.isEmpty) {
    return '$head$close';
  }
  final String flat = '$head${parts.join(', ')}$close';
  // One more column for the comma or semicolon that follows.
  if (!flat.contains('\n') && lead + flat.length + 1 <= _width) {
    return flat;
  }
  final String pad = ' ' * (indent + 2);
  return '$head\n${parts.map((String p) => '$pad$p,\n').join()}'
      '${' ' * indent}$close';
}
