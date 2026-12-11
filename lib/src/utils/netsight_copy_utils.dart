import 'dart:convert';

import 'package:netsight/src/model/netsight_form_data_field.dart';
import 'package:netsight/src/model/netsight_form_data_file.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/utils/curl.dart';

/// Bodies whose raw text exceeds this length are pretty-printed off the UI
/// thread (via `compute`) instead of synchronously in `build`.
const int kNetSightSimpleAsyncThreshold = 100000;

/// Test hook: counts [prettyPrintSimpleText] invocations when non-null, so
/// tests can assert the Simple view memoizes instead of re-formatting on
/// every rebuild. Null (the default) disables counting.
int? _debugPrettyPrintCount;

set debugPrettyPrintCounter(int? value) => _debugPrettyPrintCount = value;
int? get debugPrettyPrintCounter => _debugPrettyPrintCount;

/// Pretty-prints [input] as JSON with a 2-space indent.
///
/// This is a top-level function so it can be passed to `compute` as an
/// isolate entry point. Non-JSON input is returned unchanged.
String prettyPrintSimpleText(String input) {
  if (_debugPrettyPrintCount != null) {
    _debugPrettyPrintCount = _debugPrettyPrintCount! + 1;
  }
  final trimmed = input.trim();
  if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
      (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
    try {
      return const JsonEncoder.withIndent('  ').convert(jsonDecode(trimmed));
    } catch (_) {
      return input;
    }
  }
  return input;
}

/// Whether [rawText] should be formatted off the UI thread.
bool simpleTextNeedsAsyncFormatting(String rawText) =>
    rawText.length > kNetSightSimpleAsyncThreshold;

/// Kind of body shown in the Simple view of a call details tab.
enum NetSightSimpleBodyKind {
  /// Pretty-printed JSON text.
  json,

  /// Plain displayable text (text/xml/other non-JSON bodies).
  text,

  /// No body at all.
  none,
}

/// Builds plain-text clipboard payloads from a captured call.
///
/// Hidden sections are left out of every payload. These functions are pure so
/// they can be unit tested without a Flutter binding.
class NetSightCopyUtils {
  const NetSightCopyUtils._();

  /// Test hook forwarding to [debugPrettyPrintCounter].
  static int? get debugPrettyPrintCounter => _debugPrettyPrintCount;
  static set debugPrettyPrintCounter(int? value) =>
      _debugPrettyPrintCount = value;

  static String fullUrl(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideServer) {
      return '';
    }
    final String uri = call.uri;
    if (uri.isNotEmpty) {
      return visibility.hideRequestQueryParameters ? _withoutQuery(uri) : uri;
    }

    final String base = baseUrl(call, visibility: visibility);
    final String path = endpoint(call, visibility: visibility);
    if (base.isEmpty) {
      return path;
    }
    if (path.isEmpty) {
      return base;
    }
    return '$base${path.startsWith('/') ? '' : '/'}$path';
  }

  static String baseUrl(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideServer) {
      return '';
    }
    if (call.uri.isNotEmpty) {
      try {
        final parsed = Uri.parse(call.uri);
        if (parsed.scheme.isNotEmpty && parsed.authority.isNotEmpty) {
          return '${parsed.scheme}://${parsed.authority}';
        }
      } catch (_) {}
    }
    if (call.server.isEmpty) {
      return '';
    }
    if (call.server.contains('://')) {
      return call.server;
    }
    return '${call.secure ? 'https' : 'http'}://${call.server}';
  }

  static String endpoint(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    String path = call.endpoint;
    if (visibility.hideRequestQueryParameters) {
      return _withoutQuery(path);
    }
    final entries = call.request?.queryParameters.entries ?? [];
    if (entries.isEmpty) {
      if (path.isEmpty && call.uri.isNotEmpty) {
        try {
          path = Uri.parse(call.uri).path;
        } catch (_) {}
      }
      return path;
    }
    final query = entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('&');
    return '$path${path.contains('?') ? '&' : '?'}$query';
  }

  static String methodAndUrl(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    final url = fullUrl(call, visibility: visibility);
    return url.isEmpty ? call.method : '${call.method} $url'.trim();
  }

  static String requestHeaders(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideRequestHeaders) {
      return '';
    }
    final headers = call.request?.headers ?? const <String, String>{};
    return _join([
      for (final entry in headers.entries) '${entry.key}: ${entry.value}',
    ]);
  }

  static String requestQueryParameters(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideRequestQueryParameters) {
      return '';
    }
    final params = call.request?.queryParameters ?? const <String, dynamic>{};
    return _join([
      for (final entry in params.entries) '${entry.key}: ${entry.value}',
    ]);
  }

  static String requestCookies(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideRequestCookies) {
      return '';
    }
    return _join([
      for (final cookie in call.request?.cookies ?? [])
        '${cookie.name}=${cookie.value}',
    ]);
  }

  static String requestFormData(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideRequestFormData) {
      return '';
    }
    return _join([
      for (final field in call.request?.formDataFields ?? [])
        '${field.name}: ${field.value}',
      for (final file in call.request?.formDataFiles ?? [])
        '${file.fileName}: ${file.contentType} / ${file.length} B',
    ]);
  }

  static String requestBody(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideRequestBody) {
      return '';
    }
    return _prettyBody(call.request?.body);
  }

  /// Text displayed and copied in the Simple request view.
  ///
  /// Returns the pretty-printed JSON body, or (when there is no body) the
  /// query parameters as a pretty JSON object. Returns an empty string when
  /// the request has no body and no query parameters, or when the relevant
  /// section is hidden. Non-JSON bodies are returned via [_prettyBody].
  static String simpleRequestText(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (!visibility.hideRequestBody) {
      final body = call.request?.body;
      if (_hasBodyContent(body)) {
        return _prettyBody(body);
      }
    }
    if (!visibility.hideRequestQueryParameters) {
      final params = call.request?.queryParameters ?? const <String, dynamic>{};
      if (params.isNotEmpty) {
        return _prettyQueryParameters(params);
      }
    }
    // No JSON/text body to show: fall back to form data fields/files so the
    // Simple view still shows something meaningful for form posts.
    if (!visibility.hideRequestFormData) {
      final fields =
          call.request?.formDataFields ?? const <NetSightFormDataField>[];
      final files =
          call.request?.formDataFiles ?? const <NetSightFormDataFile>[];
      if (fields.isNotEmpty || files.isNotEmpty) {
        return requestFormData(call, visibility: visibility);
      }
    }
    return '';
  }

  /// Raw (not pretty-printed) Simple request text.
  ///
  /// Same selection logic as [simpleRequestText] — body first, then query
  /// parameters as a JSON object, then form data — but JSON bodies are
  /// returned unformatted so large bodies can be pretty-printed off the UI
  /// thread with [prettyPrintSimpleText] and the result memoized. Small
  /// bodies can keep using [simpleRequestText] directly.
  static String simpleRequestRawText(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (!visibility.hideRequestBody) {
      final body = call.request?.body;
      if (_hasBodyContent(body)) {
        return _rawBody(body);
      }
    }
    if (!visibility.hideRequestQueryParameters) {
      final params =
          call.request?.queryParameters ?? const <String, dynamic>{};
      if (params.isNotEmpty) {
        try {
          return jsonEncode(params);
        } catch (_) {
          return params.toString();
        }
      }
    }
    if (!visibility.hideRequestFormData) {
      final fields =
          call.request?.formDataFields ?? const <NetSightFormDataField>[];
      final files =
          call.request?.formDataFiles ?? const <NetSightFormDataFile>[];
      if (fields.isNotEmpty || files.isNotEmpty) {
        return requestFormData(call, visibility: visibility);
      }
    }
    return '';
  }

  /// Raw (not pretty-printed) Simple response text. See
  /// [simpleRequestRawText].
  static String simpleResponseRawText(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideResponseBody) {
      return '';
    }
    final body = call.response?.body;
    if (!_hasBodyContent(body)) {
      return '';
    }
    return _rawBody(body);
  }

  /// Kind of body for already-resolved Simple [text]. Avoids recomputing the
  /// text just to classify it.
  static NetSightSimpleBodyKind simpleBodyKindForText(String text) {
    if (text.isEmpty) {
      return NetSightSimpleBodyKind.none;
    }
    return _isJsonText(text)
        ? NetSightSimpleBodyKind.json
        : NetSightSimpleBodyKind.text;
  }

  /// Kind of body the Simple request view should render for [call].
  static NetSightSimpleBodyKind simpleRequestBodyKind(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) =>
      simpleBodyKindForText(simpleRequestText(call, visibility: visibility));

  /// Text displayed and copied in the Simple response view.
  ///
  /// Returns the pretty-printed JSON body, or the plain body text. Returns an
  /// empty string when there is no body or the body is hidden.
  static String simpleResponseText(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideResponseBody) {
      return '';
    }
    final body = call.response?.body;
    if (!_hasBodyContent(body)) {
      return '';
    }
    return _prettyBody(body);
  }

  /// Kind of body the Simple response view should render for [call].
  static NetSightSimpleBodyKind simpleResponseBodyKind(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) =>
      simpleBodyKindForText(
        simpleResponseText(call, visibility: visibility),
      );

  static String request(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    return _join([
      methodAndUrl(call, visibility: visibility),
      requestHeaders(call, visibility: visibility),
      requestQueryParameters(call, visibility: visibility),
      requestBody(call, visibility: visibility),
    ]);
  }

  static String responseHeaders(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideResponseHeaders) {
      return '';
    }
    final headers = call.response?.headers ?? const <String, String>{};
    return _join([
      for (final entry in headers.entries) '${entry.key}: ${entry.value}',
    ]);
  }

  static String responseBody(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    if (visibility.hideResponseBody) {
      return '';
    }
    return _prettyBody(call.response?.body);
  }

  static String response(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    final status = call.response?.status;
    return _join([
      if (!visibility.hideResponseStatus && status != null) '$status',
      responseHeaders(call, visibility: visibility),
      responseBody(call, visibility: visibility),
    ]);
  }

  static String wholeCall(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    return [
      request(call, visibility: visibility),
      response(call, visibility: visibility),
    ].where((part) => part.trim().isNotEmpty).join('\n\n');
  }

  static String curl(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    final scrubbed = NetSightHttpCall(call.id)
      ..method = call.method
      ..endpoint = call.endpoint
      ..server = visibility.hideServer ? '' : call.server
      ..secure = call.secure
      ..request = NetSightHttpRequest();

    final request = scrubbed.request!;
    if (!visibility.hideRequestHeaders) {
      final headers = call.request?.headers ?? const <String, String>{};
      request.headers = {
        for (final entry in headers.entries)
          if (!(visibility.hideRequestCookies &&
              entry.key.toLowerCase() == 'cookie'))
            entry.key: entry.value,
      };
    }
    if (!visibility.hideRequestQueryParameters) {
      request.queryParameters = Map<String, dynamic>.from(
        call.request?.queryParameters ?? <String, dynamic>{},
      );
    }
    if (!visibility.hideRequestBody) {
      final body = call.request?.body;
      if (body != null) {
        request.body = body;
      }
    }

    return Curl.getCurlCommand(scrubbed);
  }

  static String _join(Iterable<String> parts) =>
      parts.where((part) => part.trim().isNotEmpty).join('\n');

  static bool _hasBodyContent(dynamic body) {
    if (body == null) {
      return false;
    }
    if (body is String) {
      return body.trim().isNotEmpty;
    }
    if (body is Stream) {
      return false;
    }
    if (body is Map) {
      return body.isNotEmpty;
    }
    if (body is List) {
      return body.isNotEmpty;
    }
    return true;
  }

  static String _prettyQueryParameters(Map<String, dynamic> params) {
    try {
      return const JsonEncoder.withIndent('  ').convert(params);
    } catch (_) {
      return params.toString();
    }
  }

  static bool _isJsonText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    final first = trimmed[0];
    if (first != '{' && first != '[') {
      return false;
    }
    try {
      jsonDecode(trimmed);
      return true;
    } catch (_) {
      return false;
    }
  }

  static String _prettyBody(dynamic body) {
    if (body == null) {
      return '';
    }
    if (body is String) {
      final trimmed = body.trim();
      if (trimmed.isEmpty) {
        return body;
      }
      if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
          (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
        try {
          return const JsonEncoder.withIndent('  ')
              .convert(jsonDecode(trimmed));
        } catch (_) {
          return body;
        }
      }
      return body;
    }
    if (body is Map || body is List) {
      try {
        return const JsonEncoder.withIndent('  ').convert(body);
      } catch (_) {
        return body.toString();
      }
    }
    return body.toString();
  }

  static String _rawBody(dynamic body) {
    if (body == null) {
      return '';
    }
    return body is String ? body : body.toString();
  }

  static String _withoutQuery(String value) {
    final queryStart = value.indexOf('?');
    if (queryStart == -1) {
      return value;
    }
    final fragmentStart = value.indexOf('#', queryStart);
    return value.substring(0, queryStart) +
        (fragmentStart == -1 ? '' : value.substring(fragmentStart));
  }
}
