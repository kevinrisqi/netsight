import 'dart:convert';
import 'dart:typed_data';

import 'package:netsight/src/model/netsight_http_request.dart';

/// Single place that turns a captured body (`dynamic`) into text.
///
/// Bodies reach NetSight as a `String`, an already-decoded `Map`/`List`
/// (Dio), raw bytes (`Uint8List`/`List<int>`), a `Stream`, or null. Every
/// surface (display, copy, cURL, HAR, TXT export) goes through here so they
/// agree on how each shape is rendered.
class NetSightBodyText {
  const NetSightBodyText._();

  /// Body text older Dio adapters stored for `FormData` requests. The real
  /// data lives in `formDataFields` / `formDataFiles`.
  static const String formDataPlaceholder = 'Form data';

  /// Whether [body] is raw bytes: a `Uint8List`, or a non-empty `List<int>`
  /// whose items are all valid byte values (0..255). Already-decoded JSON
  /// arrays are `List<dynamic>` and never count as binary.
  static bool isBinary(dynamic body) {
    if (body is Uint8List) {
      return true;
    }
    if (body is List<int>) {
      if (body.isEmpty) {
        return false;
      }
      for (final value in body) {
        if (value < 0 || value > 255) {
          return false;
        }
      }
      return true;
    }
    return false;
  }

  /// Number of bytes in a binary [body] (see [isBinary]).
  static int binaryLength(dynamic body) => (body as List).length;

  /// Text shown in place of a binary body of [length] bytes.
  static String binaryPlaceholder(int length) => '<binary data, $length bytes>';

  /// Body as text that goes over the wire.
  ///
  /// - `String` is returned as is.
  /// - Decoded `Map`/`List` is encoded as compact JSON (unencodable leaves
  ///   fall back to `toString()`).
  /// - Binary bodies yield [binaryPlaceholder] (an empty one yields '').
  ///   Callers that need the bytes check [isBinary] first.
  /// - `Stream` and null yield ''.
  /// - Anything else yields `toString()`.
  static String wireText(dynamic body) {
    if (body == null || body is Stream) {
      return '';
    }
    if (body is String) {
      return body;
    }
    if (isBinary(body)) {
      final length = binaryLength(body);
      return length == 0 ? '' : binaryPlaceholder(length);
    }
    if (body is Map || body is List) {
      try {
        return jsonEncode(body, toEncodable: _toEncodable);
      } catch (_) {
        return body.toString();
      }
    }
    return body.toString();
  }

  /// Whether the request carries multipart form data (fields or files).
  static bool hasFormData(NetSightHttpRequest? request) =>
      (request?.formDataFields?.isNotEmpty ?? false) ||
      (request?.formDataFiles?.isNotEmpty ?? false);

  /// The request body, or null when it is only the empty / `'Form data'`
  /// placeholder of a form-data request (the form lists take precedence).
  static dynamic requestPayload(NetSightHttpRequest? request) {
    final dynamic body = request?.body;
    if (hasFormData(request) &&
        (body == null || body == '' || body == formDataPlaceholder)) {
      return null;
    }
    return body;
  }

  /// URL-encodes [map] as `k=v&k2=v2` (iterables repeat the key).
  static String encodeQuery(Map<dynamic, dynamic> map) {
    final params = <String, dynamic>{};
    map.forEach((key, value) {
      params['$key'] = value is Iterable
          ? value.map((e) => '$e').toList()
          : (value == null ? '' : '$value');
    });
    return Uri(queryParameters: params.isEmpty ? null : params).query;
  }

  static Object? _toEncodable(Object? o) => o.toString();
}
