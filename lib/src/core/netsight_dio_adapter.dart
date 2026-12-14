import 'package:netsight/netsight.dart';
import 'package:netsight/src/core/netsight_body_copy.dart';
import 'package:netsight/src/core/netsight_id_generator.dart';

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class NetSightDioAdapter extends InterceptorsWrapper with NetSightAdapter {
  /// Key in [RequestOptions.extra] under which the id of the captured call is
  /// kept. It survives `RequestOptions.copyWith`, and it is regenerated on
  /// every request, so retries that reuse the same options object get a new
  /// call instead of overwriting the previous one.
  static const String callIdExtraKey = 'netsight_id';

  /// Handles dio request and creates netsight http call based on it
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _guard('request', () => _captureRequest(options));
    handler.next(options);
  }

  /// Handles dio response and adds data to netsight http call
  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _guard('response', () => _captureResponse(response));
    handler.next(response);
  }

  /// Handles error and adds data to netsight http call
  @override
  void onError(DioException error, ErrorInterceptorHandler handler) {
    _guard('error', () => _captureError(error));
    handler.next(error);
  }

  void _captureRequest(RequestOptions options) {
    final core = netsightCoreOrNull;
    if (core == null) {
      return;
    }

    final id = NetSightIdGenerator.next();
    if (!_storeCallId(options, id)) {
      return;
    }
    final call = NetSightHttpCall(id);

    final uri = options.uri;
    call.method = options.method;
    var path = options.uri.path;
    if (path.isEmpty) {
      path = '/';
    }
    call
      ..endpoint = path
      ..server = uri.host
      ..client = 'Dio'
      ..uri = options.uri.toString();

    if (uri.scheme == 'https') {
      call.secure = true;
    }

    final request = NetSightHttpRequest();

    final dynamic data = options.data;
    if (data == null) {
      request
        ..size = 0
        ..body = '';
    } else if (data is FormData) {
      // The body stays empty: the form fields and files below describe it.
      request
        ..size = _formDataSize(data)
        ..body = '';

      if (data.fields.isNotEmpty) {
        final fields = <NetSightFormDataField>[];
        for (var entry in data.fields) {
          fields.add(NetSightFormDataField(entry.key, entry.value));
        }
        request.formDataFields = fields;
      }

      if (data.files.isNotEmpty) {
        final files = <NetSightFormDataFile>[];
        for (var entry in data.files) {
          files.add(
            NetSightFormDataFile(
              entry.value.filename,
              entry.value.contentType.toString(),
              entry.value.length,
              fieldName: entry.key,
            ),
          );
        }

        request.formDataFiles = files;
      }
    } else {
      request
        ..size = _bodySize(data)
        ..body = netSightCopyBody(data);
    }

    request
      ..time = DateTime.now()
      ..headers = NetSightParser.parseHeaders(headers: options.headers)
      ..contentType = options.contentType.toString()
      ..queryParameters = uri.queryParameters;

    call
      ..request = request
      ..response = NetSightHttpResponse();

    _guardFuture('addCall', core.addCall(call));
  }

  void _captureResponse(Response<dynamic> response) {
    final core = netsightCoreOrNull;
    final id = _readCallId(response.requestOptions);
    if (core == null || id == null) {
      return;
    }

    final httpResponse = _buildResponse(response)..time = DateTime.now();
    _guardFuture('addResponse', core.addResponse(httpResponse, id));
  }

  void _captureError(DioException error) {
    final core = netsightCoreOrNull;
    final id = _readCallId(error.requestOptions);
    if (core == null || id == null) {
      return;
    }

    final httpError = NetSightHttpError()
      ..error = error.toString()
      ..stackTrace = error.stackTrace;

    _guardFuture('addError', core.addError(httpError, id));

    final errorResponse = error.response;
    if (errorResponse == null) {
      final httpResponse = NetSightHttpResponse()
        ..time = DateTime.now()
        ..status = -1;
      _guardFuture('addResponse', core.addResponse(httpResponse, id));
    } else {
      final httpResponse = _buildResponse(errorResponse)
        ..time = DateTime.now();
      _guardFuture('addResponse', core.addResponse(httpResponse, id));
      // Only a summary of the failure is kept: the DioException itself holds
      // the full request options (headers, body) and would bypass redaction.
      core.addLog(
        NetSightLog(
          message: error.toString(),
          level: DiagnosticLevel.error,
          error: error.error?.toString() ?? error.type.name,
          stackTrace: error.stackTrace,
        ),
      );
    }
  }

  NetSightHttpResponse _buildResponse(Response<dynamic> response) {
    final httpResponse = NetSightHttpResponse()..status = response.statusCode;

    final dynamic data = response.data;
    if (data == null) {
      httpResponse
        ..body = ''
        ..size = 0;
    } else {
      httpResponse
        ..body = netSightCopyBody(data)
        ..size = _contentLength(response) ?? _bodySize(data);
    }

    final headers = <String, String>{};
    response.headers.forEach((header, values) {
      headers[header] = values.join(', ');
    });
    httpResponse.headers = headers;
    return httpResponse;
  }

  /// Stores [id] in the options. Returns false when that is not possible.
  bool _storeCallId(RequestOptions options, int id) {
    try {
      options.extra[callIdExtraKey] = id;
      return true;
    } catch (_) {
      try {
        options.extra = <String, dynamic>{...options.extra, callIdExtraKey: id};
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  int? _readCallId(RequestOptions options) {
    final id = options.extra[callIdExtraKey];
    return id is int ? id : null;
  }

  /// Size announced by the content-length header, when present and valid.
  int? _contentLength(Response<dynamic> response) {
    final values = response.headers[Headers.contentLengthHeader];
    if (values == null || values.isEmpty) {
      return null;
    }
    final length = int.tryParse(values.first.trim());
    return length != null && length >= 0 ? length : null;
  }

  /// Size in bytes of a request/response [data] payload as sent on the wire
  /// (JSON for decoded maps and lists), or 0 when it cannot be determined.
  int _bodySize(dynamic data) {
    try {
      if (data is String) {
        return utf8.encode(data).length;
      }
      if (data is Uint8List || data is List<int>) {
        return (data as List<int>).length;
      }
      if (data is Map || data is List) {
        return utf8
            .encode(jsonEncode(data, toEncodable: (o) => o.toString()))
            .length;
      }
      if (data is FormData) {
        return _formDataSize(data);
      }
    } catch (_) {}
    return 0;
  }

  int _formDataSize(FormData data) {
    var size = 0;
    for (final field in data.fields) {
      size += utf8.encode(field.key).length + utf8.encode(field.value).length;
    }
    for (final file in data.files) {
      size += file.value.length;
    }
    return size;
  }

  /// Runs [capture] and swallows every error: inspecting a request must never
  /// break the request itself.
  void _guard(String stage, void Function() capture) {
    try {
      capture();
    } catch (error) {
      NetSightUtils.log('NetSight failed to capture $stage: $error');
    }
  }

  /// Catches asynchronous errors of futures returned by custom storages.
  void _guardFuture(String stage, FutureOr<void> result) {
    if (result is Future) {
      result.catchError((Object error) {
        NetSightUtils.log('NetSight failed to store $stage: $error');
      });
    }
  }
}
