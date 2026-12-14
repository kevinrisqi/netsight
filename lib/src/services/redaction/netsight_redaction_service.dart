import 'dart:convert';

import 'package:netsight/src/model/netsight_configuration.dart';
import 'package:netsight/src/model/netsight_cookie.dart';
import 'package:netsight/src/model/netsight_form_data_field.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/model/netsight_log.dart';

/// Service responsible for redacting sensitive information from HTTP calls at capture time.
class NetSightRedactionService {
  final Set<String> _headersLower;
  final Set<String> _bodyKeysLower;
  final String _replacement;

  NetSightRedactionService({required NetSightConfiguration configuration})
    : _headersLower = configuration.redactedHeaders
          .map((e) => e.toLowerCase())
          .toSet(),
      _bodyKeysLower = configuration.redactedBodyKeys
          .map((e) => e.toLowerCase())
          .toSet(),
      _replacement = configuration.redactionReplacement;

  /// Returns true if any redaction rules are configured.
  bool get isEnabled => _headersLower.isNotEmpty || _bodyKeysLower.isNotEmpty;

  /// Redacts sensitive information from [call].
  void redactCall(NetSightHttpCall call) {
    if (!isEnabled) {
      return;
    }
    if (_bodyKeysLower.isNotEmpty && call.uri.isNotEmpty) {
      call.uri = _redactUriString(call.uri);
    }
    if (_bodyKeysLower.isNotEmpty && call.endpoint.isNotEmpty) {
      call.endpoint = _redactUriString(call.endpoint);
    }
    if (call.request != null) {
      redactRequest(call.request!);
    }
    if (call.response != null) {
      redactResponse(call.response!);
    }
  }

  /// Redacts sensitive information from [request].
  void redactRequest(NetSightHttpRequest request) {
    if (!isEnabled) {
      return;
    }

    // Redact headers
    if (_headersLower.isNotEmpty && request.headers.isNotEmpty) {
      final sanitizedHeaders = <String, String>{};
      for (final entry in request.headers.entries) {
        if (_headersLower.contains(entry.key.toLowerCase())) {
          sanitizedHeaders[entry.key] = _replacement;
        } else {
          sanitizedHeaders[entry.key] = entry.value;
        }
      }
      request.headers = sanitizedHeaders;
    }

    // Redact cookies
    if (request.cookies.isNotEmpty) {
      final shouldRedactAllCookies = _headersLower.contains('cookie');
      final sanitizedCookies = <NetSightCookie>[];
      for (final cookie in request.cookies) {
        if (shouldRedactAllCookies ||
            _headersLower.contains(cookie.name.toLowerCase()) ||
            _bodyKeysLower.contains(cookie.name.toLowerCase())) {
          sanitizedCookies.add(NetSightCookie(cookie.name, _replacement));
        } else {
          sanitizedCookies.add(cookie);
        }
      }
      request.cookies = sanitizedCookies;
    }

    // Redact query parameters
    if (_bodyKeysLower.isNotEmpty && request.queryParameters.isNotEmpty) {
      final sanitizedQueryParams = <String, dynamic>{};
      for (final entry in request.queryParameters.entries) {
        if (_bodyKeysLower.contains(entry.key.toLowerCase())) {
          sanitizedQueryParams[entry.key] = _replacement;
        } else {
          sanitizedQueryParams[entry.key] = entry.value;
        }
      }
      request.queryParameters = sanitizedQueryParams;
    }

    // Redact form data fields
    if (_bodyKeysLower.isNotEmpty && request.formDataFields != null) {
      final sanitizedFields = <NetSightFormDataField>[];
      for (final field in request.formDataFields!) {
        if (_bodyKeysLower.contains(field.name.toLowerCase())) {
          sanitizedFields.add(NetSightFormDataField(field.name, _replacement));
        } else {
          sanitizedFields.add(field);
        }
      }
      request.formDataFields = sanitizedFields;
    }

    // Redact body
    if (_bodyKeysLower.isNotEmpty && request.body != null) {
      request.body = _redactBody(request.body);
    }
  }

  /// Redacts sensitive information from [response].
  void redactResponse(NetSightHttpResponse response) {
    if (!isEnabled) {
      return;
    }

    // Redact headers
    if (_headersLower.isNotEmpty && response.headers != null) {
      final sanitizedHeaders = <String, String>{};
      for (final entry in response.headers!.entries) {
        if (_headersLower.contains(entry.key.toLowerCase())) {
          sanitizedHeaders[entry.key] = _replacement;
        } else {
          sanitizedHeaders[entry.key] = entry.value;
        }
      }
      response.headers = sanitizedHeaders;
    }

    // Redact body
    if (_bodyKeysLower.isNotEmpty && response.body != null) {
      response.body = _redactBody(response.body);
    }
  }

  /// Scrubs free text such as error messages, which may embed full URLs
  /// (e.g. `HttpException ... uri = https://host/path?token=secret`) or header
  /// dumps. Values of redacted query parameters and redacted headers are
  /// replaced with the replacement text.
  String redactText(String text) {
    if (!isEnabled || text.isEmpty) {
      return text;
    }
    var result = text;

    if (_bodyKeysLower.isNotEmpty) {
      result = result.replaceAllMapped(_queryPairPattern, (match) {
        final key = match.group(2)!;
        String decodedKey;
        try {
          decodedKey = Uri.decodeQueryComponent(key);
        } catch (_) {
          decodedKey = key;
        }
        if (_bodyKeysLower.contains(decodedKey.toLowerCase())) {
          return '${match.group(1)}$key=${Uri.encodeQueryComponent(_replacement)}';
        }
        return match.group(0)!;
      });
    }

    for (final header in _headersLower) {
      final pattern = RegExp(
        '(\\b${RegExp.escape(header)}["\']?\\s*[:=]\\s*["\']?)([^\\r\\n,;}"\']*)',
        caseSensitive: false,
      );
      result = result.replaceAllMapped(
        pattern,
        (match) => '${match.group(1)}$_replacement',
      );
    }
    return result;
  }

  /// Returns [log] with message and error text scrubbed by [redactText]. The
  /// same instance is returned when nothing had to change.
  NetSightLog redactLog(NetSightLog log) {
    if (!isEnabled) {
      return log;
    }
    final message = redactText(log.message);
    final rawError = log.error;
    final error = rawError == null ? null : redactText(rawError.toString());
    final errorChanged = rawError != null && error != rawError.toString();
    if (message == log.message && !errorChanged) {
      return log;
    }
    return NetSightLog(
      message: message,
      level: log.level,
      timestamp: log.timestamp,
      tag: log.tag,
      error: errorChanged ? error : rawError,
      stackTrace: log.stackTrace,
    );
  }

  static final RegExp _queryPairPattern = RegExp(
    '([?&])([^=&\\s\'"#<>]+)=([^&\\s\'"#<>]*)',
  );

  /// Redacts sensitive query parameters inside a URI string.
  String _redactUriString(String uriStr) {
    try {
      final parsed = Uri.parse(uriStr);
      if (!parsed.hasQuery) {
        return uriStr;
      }
      final queryParams = Map<String, dynamic>.from(parsed.queryParameters);
      var wasModified = false;
      for (final key in queryParams.keys) {
        if (_bodyKeysLower.contains(key.toLowerCase())) {
          queryParams[key] = _replacement;
          wasModified = true;
        }
      }
      if (wasModified) {
        return parsed.replace(queryParameters: queryParams).toString();
      }
    } catch (_) {}
    return uriStr;
  }

  /// Recursively walks and redacts maps/lists/json strings or urlencoded query strings.
  dynamic _redactBody(dynamic body) {
    if (_bodyKeysLower.isEmpty || body == null) {
      return body;
    }

    if (body is Map) {
      final sanitized = <dynamic, dynamic>{};
      for (final entry in body.entries) {
        final keyStr = entry.key.toString();
        if (_bodyKeysLower.contains(keyStr.toLowerCase())) {
          sanitized[entry.key] = _replacement;
        } else {
          sanitized[entry.key] = _redactBody(entry.value);
        }
      }
      return sanitized;
    }

    if (body is List) {
      return body.map(_redactBody).toList();
    }

    if (body is String) {
      final trimmed = body.trim();
      if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
          (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
        try {
          final decoded = jsonDecode(trimmed);
          final redacted = _redactBody(decoded);
          return jsonEncode(redacted);
        } catch (_) {
          return body;
        }
      }

      // Handle x-www-form-urlencoded strings (e.g. "user=netsight&password=secret&token=123")
      if (trimmed.contains('=') &&
          !trimmed.contains('\n') &&
          !trimmed.contains('{')) {
        final pairs = trimmed.split('&');
        var wasModified = false;
        final sanitizedPairs = pairs.map((pair) {
          final eqIndex = pair.indexOf('=');
          if (eqIndex != -1) {
            final key = pair.substring(0, eqIndex);
            final keyDecoded = Uri.decodeQueryComponent(key);
            if (_bodyKeysLower.contains(keyDecoded.toLowerCase())) {
              wasModified = true;
              return '$key=${Uri.encodeQueryComponent(_replacement)}';
            }
          }
          return pair;
        }).toList();

        if (wasModified) {
          return sanitizedPairs.join('&');
        }
      }
    }

    return body;
  }
}
