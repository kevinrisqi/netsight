import 'dart:convert';

import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/utils/curl.dart';

/// Builds plain-text clipboard payloads from a captured call.
///
/// Hidden sections are left out of every payload. These functions are pure so
/// they can be unit tested without a Flutter binding.
class NetSightCopyUtils {
  const NetSightCopyUtils._();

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
