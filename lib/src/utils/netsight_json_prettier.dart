import 'dart:convert';

/// Pretty-prints JSON bodies with a two-space indent.
///
/// This is the single implementation shared by the request/response body
/// display, field search, clipboard payloads, console logging, and exports,
/// so every surface shows the same formatted JSON. Bodies are sniffed by
/// content, not by header: a `Map`, `List`, or a string that opens with `{`
/// or `[` counts as JSON even when the content-type is missing, `text/plain`,
/// or a `+json` media type. Strings that fail to decode are returned
/// unchanged, and non-JSON text passes through untouched.
class NetSightJsonPrettier {
  const NetSightJsonPrettier._();

  static final JsonEncoder _encoder = JsonEncoder.withIndent(
    '  ',
    (Object? o) => o.toString(),
  );

  /// Whether [body] looks like a JSON object or array, by content alone.
  static bool isJsonBody(dynamic body) {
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
    if (body is String) {
      final trimmed = body.trim();
      if (trimmed.isEmpty) {
        return body;
      }
      if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
        return body;
      }
      try {
        return _encoder.convert(json.decode(trimmed));
      } catch (_) {
        return body;
      }
    }
    try {
      return _encoder.convert(body);
    } catch (_) {
      return body.toString();
    }
  }
}
