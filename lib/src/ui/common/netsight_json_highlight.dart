import 'package:flutter/material.dart';
import 'package:netsight/src/ui/common/theme.dart';

/// Syntax-highlighted, selectable JSON text.
///
/// Ported from the Racoon logger formatter (`RaccoonFormatter`): keys are
/// purple and bold, string values green, numbers blue, booleans/null orange
/// and bold, and structural characters (`{ } [ ] , :`) grey and bold.
///
/// The input must already be pretty-printed (see `NetSightJsonPrettier`);
/// this widget only colors the text, it does not reformat it. JSON strings
/// never contain literal newlines, so each output line can be highlighted
/// independently, which keeps it safe to use on lazily built chunks.
class NetSightJsonHighlight extends StatelessWidget {
  const NetSightJsonHighlight({required this.text, this.style, super.key});

  /// Pretty-printed JSON text to render.
  final String text;

  /// Base text style; token colors and weights are applied on top.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return SelectableText.rich(
      TextSpan(
        style: style,
        children: buildJsonSpans(
          text,
          brightness: NetSightAppTheme.resolveBrightness(context),
        ),
      ),
    );
  }

  /// Builds the colored [TextSpan]s for one pretty-printed JSON [jsonText].
  ///
  /// The default (light) palette is the Racoon one. In [Brightness.dark] the
  /// same hues use lighter shades so they stay readable on dark surfaces.
  static List<InlineSpan> buildJsonSpans(
    String jsonText, {
    Brightness brightness = Brightness.light,
  }) {
    final palette = _JsonPalette.of(brightness);
    final lines = jsonText.split('\n');
    return <InlineSpan>[
      for (var i = 0; i < lines.length; i++) ...[
        ..._highlightLine(lines[i], palette),
        if (i != lines.length - 1) const TextSpan(text: '\n'),
      ],
    ];
  }

  static List<TextSpan> _highlightLine(String line, _JsonPalette palette) {
    final spans = <TextSpan>[];

    // Preserve the indentation spaces that trimLeft would remove.
    final leadingSpaces = line.length - line.trimLeft().length;
    if (leadingSpaces > 0) {
      spans.add(TextSpan(text: ' ' * leadingSpaces));
    }

    final trimmed = line.trimLeft();
    if (trimmed.isEmpty) {
      return spans;
    }

    var i = 0;
    while (i < trimmed.length) {
      final char = trimmed[i];

      // Quoted strings: property keys vs string values.
      if (char == '"') {
        final end = _findStringEnd(trimmed, i + 1);
        final isKey =
            end < trimmed.length - 1 &&
            trimmed.substring(end + 1).trimLeft().startsWith(':');

        spans.add(
          TextSpan(
            text: trimmed.substring(i, end + 1),
            style: TextStyle(
              color: isKey ? palette.key : palette.string,
              fontWeight: isKey ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        );
        i = end + 1;
        continue;
      }

      // Numbers (including a leading minus/plus).
      if (_isDigitOrSign(char)) {
        final match = RegExp(r'-?\d+\.?\d*').matchAsPrefix(trimmed, i);
        if (match != null) {
          spans.add(
            TextSpan(
              text: match.group(0),
              style: TextStyle(color: palette.number),
            ),
          );
          i = match.end;
          continue;
        }
      }

      // Booleans and null.
      final remaining = trimmed.substring(i);
      if (remaining.startsWith('true') ||
          remaining.startsWith('false') ||
          remaining.startsWith('null')) {
        final word = remaining.startsWith('true')
            ? 'true'
            : remaining.startsWith('false')
            ? 'false'
            : 'null';
        spans.add(
          TextSpan(
            text: word,
            style: TextStyle(
              color: palette.keyword,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        i += word.length;
        continue;
      }

      // Structural characters.
      if ('{[]},:'.contains(char)) {
        spans.add(
          TextSpan(
            text: char,
            style: TextStyle(
              color: palette.punctuation,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        i++;
        continue;
      }

      // Whitespace and anything else: inherit the base style.
      spans.add(TextSpan(text: char));
      i++;
    }

    return spans;
  }

  /// Returns the index of the closing quote of a JSON string, starting the
  /// search at [start] (the character after the opening quote). Escaped
  /// quotes (`\"`) are skipped.
  static int _findStringEnd(String str, int start) {
    for (var i = start; i < str.length; i++) {
      if (str[i] == '"' && (i == 0 || str[i - 1] != '\\')) {
        return i;
      }
    }
    return str.length - 1;
  }

  static bool _isDigitOrSign(String char) {
    return char == '-' ||
        char == '+' ||
        (char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57);
  }
}

/// Token colors for [NetSightJsonHighlight], per surface brightness.
class _JsonPalette {
  const _JsonPalette({
    required this.key,
    required this.string,
    required this.number,
    required this.keyword,
    required this.punctuation,
  });

  factory _JsonPalette.of(Brightness brightness) =>
      brightness == Brightness.dark ? _dark : _light;

  static final _JsonPalette _light = _JsonPalette(
    key: Colors.purple[700]!,
    string: Colors.green[700]!,
    number: Colors.blue[700]!,
    keyword: Colors.orange[700]!,
    punctuation: Colors.grey,
  );

  static final _JsonPalette _dark = _JsonPalette(
    key: Colors.purple[200]!,
    string: Colors.green[300]!,
    number: Colors.blue[300]!,
    keyword: Colors.orange[300]!,
    punctuation: Colors.grey[400]!,
  );

  final Color key;
  final Color string;
  final Color number;
  final Color keyword;
  final Color punctuation;
}
