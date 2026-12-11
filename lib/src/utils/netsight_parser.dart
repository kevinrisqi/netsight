import 'dart:convert';

import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/utils/netsight_json_prettier.dart';
import 'package:material_ui/material_ui.dart';

/// Body parser utility used to parsing body data.
class NetSightParser {
  static const String _jsonContentTypeSmall = 'content-type';
  static const String _jsonContentTypeBig = 'Content-Type';
  static const String _stream = 'Stream';

  /// Pretty-prints [body] when it is JSON, sniffed by content so a missing
  /// or non-JSON content-type cannot leave a minified one-liner behind.
  static String prettyBody(dynamic body) =>
      NetSightJsonPrettier.prettyBody(body);

  /// Whether [body] is JSON by content, regardless of its content-type.
  static bool isJsonBody(dynamic body) => NetSightJsonPrettier.isJsonBody(body);

  /// Tries to decode json. If it fails, it will return null.
  static dynamic tryDecodeJson(dynamic body) {
    if (body == null || body is Stream) {
      return null;
    }

    try {
      if (body is String) {
        if (body.isEmpty) return null;
        return json.decode(body);
      }
      if (body is Map || body is List) {
        return body;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Formats body for display and export. If body is null it will return
  /// the empty-body translation. JSON bodies — sniffed by content, not by
  /// [contentType] — are pretty-printed with a two-space indent; everything
  /// else passes through as text. [contentType] is kept for call-site
  /// compatibility but no longer gates formatting.
  static String formatBody({
    required BuildContext context,
    required dynamic body,
    String? contentType,
  }) {
    try {
      if (body == null) {
        return context.i18n(TranslationKey.callRequestBodyEmpty);
      }
      if (body is Stream) {
        return _stream;
      }
      final formatted = prettyBody(body);
      return formatted.isEmpty
          ? context.i18n(TranslationKey.callRequestBodyEmpty)
          : formatted;
    } catch (_) {
      return context.i18n(TranslationKey.parserFailed) + body.toString();
    }
  }

  /// Get content type from [headers]. It looks for json and if it can't find
  /// it, it will return unknown content type.
  static String? getContentType({
    required BuildContext context,
    Map<String, String>? headers,
  }) {
    if (headers != null) {
      if (headers.containsKey(_jsonContentTypeSmall)) {
        return headers[_jsonContentTypeSmall];
      }
      if (headers.containsKey(_jsonContentTypeBig)) {
        return headers[_jsonContentTypeBig];
      }
    }
    return context.i18n(TranslationKey.unknown);
  }

  /// Parses headers from [dynamic] to [Map<String,String>], if possible.
  /// Otherwise it will throw error.
  static Map<String, String> parseHeaders({dynamic headers}) {
    if (headers is Map<String, String>) {
      return headers;
    }

    if (headers is Map<String, dynamic>) {
      return headers.map((key, value) => MapEntry(key, value.toString()));
    }

    throw ArgumentError("Invalid headers value.");
  }
}
