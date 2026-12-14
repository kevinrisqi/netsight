import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:netsight/src/export/exporter.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/src/services/package_info/package_info_service.dart';
import 'package:netsight/src/utils/netsight_body_text.dart';
import 'package:netsight/src/utils/netsight_call_scrubber.dart';
import 'package:netsight/src/utils/netsight_headers.dart';

/// Exports calls as a HAR 1.2 archive.
class HarExporter implements Exporter {
  /// Histories with at least [isolateThreshold] calls are generated in a
  /// background isolate (when their data is sendable); smaller ones are
  /// generated in place, yielding to the event loop between batches.
  HarExporter({this.isolateThreshold = 25});

  final int isolateThreshold;

  @override
  String get fileExtension => 'har';

  @override
  Future<String> generate({
    required BuildContext? context,
    required List<NetSightHttpCall> calls,
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) async {
    final packageInfo = await PackageInfoService.getPackageInfo();
    final job = _HarJob(calls, visibility, packageInfo.version);

    if (calls.length >= isolateThreshold) {
      try {
        return await compute(_buildHar, job);
      } catch (_) {
        // Call data that cannot be sent to another isolate: build it here.
      }
    }

    final entries = <Map<String, dynamic>>[];
    for (var i = 0; i < calls.length; i++) {
      entries.add(_mapCallToEntry(calls[i], visibility));
      if (i % 20 == 19) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    return _encode(job.version, entries);
  }
}

class _HarJob {
  const _HarJob(this.calls, this.visibility, this.version);

  final List<NetSightHttpCall> calls;
  final NetSightVisibilityConfig visibility;
  final String version;
}

String _buildHar(_HarJob job) => _encode(job.version, [
  for (final call in job.calls) _mapCallToEntry(call, job.visibility),
]);

String _encode(String version, List<Map<String, dynamic>> entries) {
  final Map<String, dynamic> har = {
    'log': {
      'version': '1.2',
      'creator': {'name': 'NetSight', 'version': version},
      'entries': entries,
    },
  };
  return const JsonEncoder.withIndent('  ').convert(har);
}

const String _octetStream = 'application/octet-stream';

Map<String, dynamic> _mapCallToEntry(
  NetSightHttpCall call,
  NetSightVisibilityConfig visibility,
) {
  final request = NetSightCallScrubber.scrubRequest(call.request, visibility);
  final response = NetSightCallScrubber.scrubResponse(
    call.response,
    visibility,
  );
  final postData = _postData(request);

  return {
    'startedDateTime': call.createdTime.toUtc().toIso8601String(),
    'time': call.duration,
    'request': {
      'method': call.method.isEmpty ? 'GET' : call.method,
      'url': NetSightCallScrubber.url(call, visibility),
      'httpVersion': 'HTTP/1.1',
      'cookies': request?.cookies.map((c) => c.toJson()).toList() ?? [],
      'headers': _headers(request?.headers),
      'queryString': _queryString(request?.queryParameters),
      'postData': ?postData,
      'headersSize': -1,
      'bodySize': request?.size ?? -1,
    },
    'response': _response(response, visibility),
    'cache': {},
    'timings': {
      'send': 0,
      'wait': call.duration,
      'receive': 0,
      'dns': -1,
      'connect': -1,
      'ssl': -1,
    },
  };
}

Map<String, dynamic> _response(
  NetSightHttpResponse? response,
  NetSightVisibilityConfig visibility,
) {
  final int status = response?.status ?? 0;
  final dynamic body = response?.body;
  final String mimeType =
      _validMime(NetSightHeaders.value(response?.headers, 'content-type')) ??
      (body is Map || body is List ? 'application/json' : _octetStream);

  // `size` is the length in bytes of the content actually emitted.
  final Map<String, dynamic> content;
  if (NetSightBodyText.isBinary(body)) {
    content = {
      'size': NetSightBodyText.binaryLength(body),
      'mimeType': mimeType,
      'text': base64Encode(body as List<int>),
      'encoding': 'base64',
    };
  } else {
    final String text = NetSightBodyText.wireText(body);
    content = {
      'size': utf8.encode(text).length,
      'mimeType': mimeType,
      'text': text,
    };
  }

  return {
    'status': status < 0 ? 0 : status,
    'statusText': _statusText(status),
    'httpVersion': 'HTTP/1.1',
    // NetSight does not currently track response cookies separately.
    'cookies': [],
    'headers': _headers(response?.headers),
    'content': content,
    'redirectURL': NetSightHeaders.value(response?.headers, 'location') ?? '',
    'headersSize': -1,
    'bodySize': visibility.hideResponseSize ? -1 : (response?.size ?? -1),
  };
}

List<Map<String, String>> _headers(Map<String, String>? headers) => [
  for (final entry in headers?.entries ?? const <MapEntry<String, String>>[])
    {'name': entry.key, 'value': entry.value},
];

List<Map<String, String>> _queryString(Map<String, dynamic>? params) => [
  for (final entry in params?.entries ?? const <MapEntry<String, dynamic>>[])
    if (entry.value is Iterable)
      for (final item in entry.value as Iterable)
        {'name': entry.key, 'value': '$item'}
    else
      {'name': entry.key, 'value': '${entry.value}'},
];

/// HAR `postData`, or null when the request has no body (the key is then
/// omitted from the entry).
Map<String, dynamic>? _postData(NetSightHttpRequest? request) {
  if (request == null) {
    return null;
  }
  final String? headerType = NetSightHeaders.value(
    request.headers,
    'content-type',
  );

  if (NetSightBodyText.hasFormData(request) &&
      NetSightBodyText.wireText(request.body).isEmpty) {
    return {
      'mimeType':
          _validMime(headerType) ??
          _validMime(request.contentType) ??
          'multipart/form-data',
      'params': [
        for (final field in request.formDataFields ?? const [])
          {'name': field.name, 'value': field.value},
        for (final file in request.formDataFiles ?? const [])
          {
            'name': file.fieldName ?? 'file',
            if (file.fileName != null) 'fileName': file.fileName,
            if (_validMime(file.contentType) != null)
              'contentType': file.contentType,
          },
      ],
    };
  }

  final dynamic body = request.body;
  if (body == null || body is Stream || body == '') {
    return null;
  }
  final String mimeType =
      _validMime(headerType) ??
      _validMime(request.contentType) ??
      (body is Map || body is List ? 'application/json' : _octetStream);

  if (NetSightBodyText.isBinary(body)) {
    return {'mimeType': mimeType, 'text': NetSightBodyText.wireText(body)};
  }

  if (mimeType.toLowerCase().contains('application/x-www-form-urlencoded')) {
    final params = _urlEncodedParams(body);
    if (params != null) {
      return {'mimeType': mimeType, 'params': params};
    }
  }
  return {'mimeType': mimeType, 'text': NetSightBodyText.wireText(body)};
}

List<Map<String, String>>? _urlEncodedParams(dynamic body) {
  try {
    if (body is Map) {
      return _queryString({for (final e in body.entries) '${e.key}': e.value});
    }
    if (body is String) {
      return [
        for (final pair in body.split('&'))
          if (pair.isNotEmpty)
            {
              'name': Uri.decodeQueryComponent(
                pair.contains('=') ? pair.split('=').first : pair,
              ),
              'value': Uri.decodeQueryComponent(
                pair.contains('=') ? pair.substring(pair.indexOf('=') + 1) : '',
              ),
            },
      ];
    }
  } catch (_) {
    // Malformed encoding: fall back to the raw text.
  }
  return null;
}

/// [value] unless it is null / empty / the literal 'null'.
String? _validMime(String? value) {
  if (value == null) {
    return null;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty || trimmed == 'null' ? null : trimmed;
}

String _statusText(int? status) => _statusTexts[status] ?? '';

const Map<int, String> _statusTexts = {
  100: 'Continue',
  101: 'Switching Protocols',
  102: 'Processing',
  103: 'Early Hints',
  200: 'OK',
  201: 'Created',
  202: 'Accepted',
  203: 'Non-Authoritative Information',
  204: 'No Content',
  205: 'Reset Content',
  206: 'Partial Content',
  207: 'Multi-Status',
  208: 'Already Reported',
  226: 'IM Used',
  300: 'Multiple Choices',
  301: 'Moved Permanently',
  302: 'Found',
  303: 'See Other',
  304: 'Not Modified',
  305: 'Use Proxy',
  307: 'Temporary Redirect',
  308: 'Permanent Redirect',
  400: 'Bad Request',
  401: 'Unauthorized',
  402: 'Payment Required',
  403: 'Forbidden',
  404: 'Not Found',
  405: 'Method Not Allowed',
  406: 'Not Acceptable',
  407: 'Proxy Authentication Required',
  408: 'Request Timeout',
  409: 'Conflict',
  410: 'Gone',
  411: 'Length Required',
  412: 'Precondition Failed',
  413: 'Payload Too Large',
  414: 'URI Too Long',
  415: 'Unsupported Media Type',
  416: 'Range Not Satisfiable',
  417: 'Expectation Failed',
  418: "I'm a teapot",
  421: 'Misdirected Request',
  422: 'Unprocessable Entity',
  423: 'Locked',
  424: 'Failed Dependency',
  425: 'Too Early',
  426: 'Upgrade Required',
  428: 'Precondition Required',
  429: 'Too Many Requests',
  431: 'Request Header Fields Too Large',
  451: 'Unavailable For Legal Reasons',
  500: 'Internal Server Error',
  501: 'Not Implemented',
  502: 'Bad Gateway',
  503: 'Service Unavailable',
  504: 'Gateway Timeout',
  505: 'HTTP Version Not Supported',
  506: 'Variant Also Negotiates',
  507: 'Insufficient Storage',
  508: 'Loop Detected',
  510: 'Not Extended',
  511: 'Network Authentication Required',
};
