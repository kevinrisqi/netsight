import 'dart:convert';

import 'package:netsight/src/utils/netsight_body_text.dart';

/// Pretty-prints JSON bodies with a two-space indent.
///
/// This is the single implementation shared by the request/response body
/// display, field search, clipboard payloads, console logging, and exports,
/// so every surface shows the same formatted JSON. Bodies are sniffed by
/// content, not by header: a `Map`, `List`, or a string that opens with `{`
/// or `[` counts as JSON even when the content-type is missing, `text/plain`,
/// or a `+json` media type. Strings that fail to decode are returned
/// unchanged, and non-JSON text passes through untouched.
///
/// String bodies are re-indented without decoding them, so number literals
/// (`12345678901234567890`, `1e2`, `0.10`), key order and duplicate keys are
/// preserved exactly. Binary bodies show a `<binary data, N bytes>`
/// placeholder instead of an integer array.
class NetSightJsonPrettier {
  const NetSightJsonPrettier._();

  static final JsonEncoder _encoder = JsonEncoder.withIndent(
    '  ',
    (Object? o) => o.toString(),
  );

  /// Whether [body] looks like a JSON object or array, by content alone.
  static bool isJsonBody(dynamic body) {
    if (NetSightBodyText.isBinary(body)) {
      return false;
    }
    if (body is Map || body is List) {
      return true;
    }
    if (body is String) {
      final trimmed = body.trim();
      return trimmed.startsWith('{') || trimmed.startsWith('[');
    }
    return false;
  }

  /// Returns [body] as pretty-printed JSON when it is JSON, otherwise the
  /// body unchanged as text. Null and streamed bodies yield an empty string.
  static String prettyBody(dynamic body) {
    if (body == null || body is Stream) {
      return '';
    }
    if (NetSightBodyText.isBinary(body)) {
      return NetSightBodyText.wireText(body);
    }
    if (body is String) {
      final trimmed = body.trim();
      if (trimmed.isEmpty) {
        return body;
      }
      if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
        return body;
      }
      try {
        // Validate first; invalid JSON is returned unchanged.
        json.decode(trimmed);
      } catch (_) {
        return body;
      }
      return _reindent(trimmed);
    }
    try {
      return _encoder.convert(body);
    } catch (_) {
      return body.toString();
    }
  }

  /// Re-indents already validated JSON [source] with two spaces, matching
  /// `JsonEncoder.withIndent('  ')` output, without decoding values: string
  /// and number literals are copied verbatim. Empty `{}` / `[]` stay compact.
  static String _reindent(String source) {
    final out = StringBuffer();
    final length = source.length;
    var depth = 0;
    var i = 0;

    void newline() {
      out.writeCharCode(_lf);
      for (var level = 0; level < depth; level++) {
        out.write('  ');
      }
    }

    while (i < length) {
      final c = source.codeUnitAt(i);
      if (c == _quote) {
        var end = i + 1;
        while (end < length) {
          final d = source.codeUnitAt(end);
          if (d == _backslash) {
            end += 2;
            continue;
          }
          if (d == _quote) {
            break;
          }
          end++;
        }
        out.write(source.substring(i, end + 1));
        i = end + 1;
      } else if (c == _openBrace || c == _openBracket) {
        final closer = c == _openBrace ? _closeBrace : _closeBracket;
        var next = i + 1;
        while (next < length && _isWhitespace(source.codeUnitAt(next))) {
          next++;
        }
        if (next < length && source.codeUnitAt(next) == closer) {
          out.writeCharCode(c);
          out.writeCharCode(closer);
          i = next + 1;
        } else {
          out.writeCharCode(c);
          depth++;
          newline();
          i++;
        }
      } else if (c == _closeBrace || c == _closeBracket) {
        depth--;
        newline();
        out.writeCharCode(c);
        i++;
      } else if (c == _comma) {
        out.writeCharCode(c);
        newline();
        i++;
      } else if (c == _colon) {
        out.write(': ');
        i++;
      } else if (_isWhitespace(c)) {
        i++;
      } else {
        out.writeCharCode(c);
        i++;
      }
    }
    return out.toString();
  }

  static bool _isWhitespace(int c) =>
      c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D;

  static const int _quote = 0x22;
  static const int _backslash = 0x5C;
  static const int _comma = 0x2C;
  static const int _colon = 0x3A;
  static const int _lf = 0x0A;
  static const int _openBrace = 0x7B;
  static const int _closeBrace = 0x7D;
  static const int _openBracket = 0x5B;
  static const int _closeBracket = 0x5D;
}
