import 'dart:convert';

/// Encodes a captured request body into the bytes sent when replaying.
class NetSightReplayBodyEncoder {
  NetSightReplayBodyEncoder._();

  static const String _formUrlEncoded = 'application/x-www-form-urlencoded';

  /// Whether [body] is encoded as JSON (rather than text, bytes or a form).
  static bool isJson(dynamic body, String? contentType) =>
      (body is Map || body is List) &&
      body is! List<int> &&
      !_isFormUrlEncoded(body, contentType);

  /// Returns the bytes to send for [body], or null when there is nothing to
  /// send.
  static List<int>? encode(dynamic body, {String? contentType}) {
    if (body == null) {
      return null;
    }
    if (body is List<int>) {
      return body.isEmpty ? null : body;
    }
    if (body is String) {
      return body.isEmpty ? null : utf8.encode(body);
    }
    if (_isFormUrlEncoded(body, contentType)) {
      final query = Uri(
        queryParameters: {
          for (final entry in (body as Map).entries)
            entry.key.toString(): entry.value.toString(),
        },
      ).query;
      return query.isEmpty ? null : utf8.encode(query);
    }
    if (body is Map || body is List) {
      return utf8.encode(jsonEncode(body, toEncodable: (o) => o.toString()));
    }
    final text = body.toString();
    return text.isEmpty ? null : utf8.encode(text);
  }

  static bool _isFormUrlEncoded(dynamic body, String? contentType) =>
      body is Map &&
      (contentType?.toLowerCase().contains(_formUrlEncoded) ?? false);
}
