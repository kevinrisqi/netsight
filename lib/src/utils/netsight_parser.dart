import 'dart:convert';

import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/utils/netsight_body_text.dart';
import 'package:netsight/src/utils/netsight_headers.dart';
import 'package:netsight/src/utils/netsight_json_prettier.dart';
import 'package:material_ui/material_ui.dart';

/// Body parser utility used to parsing body data.
class NetSightParser {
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
      if (NetSightBodyText.isBinary(body)) {
        return null;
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
  }) => formatBodyWith(
    body: body,
    emptyText: context.i18n(TranslationKey.callRequestBodyEmpty),
    failedText: context.i18n(TranslationKey.parserFailed),
  );

  /// Context-free variant of [formatBody] with already-translated texts, so
  /// it can run in a background isolate.
  static String formatBodyWith({
    required dynamic body,
    required String emptyText,
    required String failedText,
  }) {
    try {
      if (body == null) {
        return emptyText;
      }
      if (body is Stream) {
        return _stream;
      }
      final formatted = prettyBody(body);
      return formatted.isEmpty ? emptyText : formatted;
    } catch (_) {
      return failedText + body.toString();
    }
  }

  /// Get content type from [headers] (case-insensitive lookup; a legacy
  /// `"[value]"` bracketed value is unwrapped). If it can't find it, it will
  /// return unknown content type.
  static String? getContentType({
    required BuildContext context,
    Map<String, String>? headers,
  }) {
    final found = NetSightHeaders.value(headers, 'content-type');
    if (found != null) {
      return found;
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
