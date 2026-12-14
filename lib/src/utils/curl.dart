import 'package:netsight/src/model/netsight_form_data_field.dart';
import 'package:netsight/src/model/netsight_form_data_file.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/utils/netsight_body_text.dart';
import 'package:netsight/src/utils/netsight_call_scrubber.dart';
import 'package:netsight/src/utils/netsight_headers.dart';

class Curl {
  static final RegExp _compressibleEncoding = RegExp(
    r'\b(gzip|deflate|br)\b',
    caseSensitive: false,
  );

  /// Builds a shell-safe cURL command based on [call].
  ///
  /// Every user-controlled token (method, headers, URL, body) is wrapped in
  /// single quotes. Sections hidden by [visibility] are left out.
  static String getCurlCommand(
    NetSightHttpCall call, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) {
    final request = NetSightCallScrubber.scrubRequest(call.request, visibility);
    final Map<String, String> headers = request?.headers ?? const {};

    final String method = call.method.trim().isEmpty
        ? 'GET'
        : call.method.trim();
    final List<String> parts = ['curl'];
    parts.add(
      method.toUpperCase() == 'HEAD' ? '-I' : '-X ${_shellQuote(method)}',
    );

    final String? acceptEncoding = NetSightHeaders.value(
      headers,
      'accept-encoding',
    );
    final bool compressed =
        acceptEncoding != null &&
        _compressibleEncoding.hasMatch(acceptEncoding);
    // The form lists win over an empty / placeholder body; a real body wins.
    final bool hasForm =
        NetSightBodyText.hasFormData(request) &&
        NetSightBodyText.wireText(request?.body).isEmpty;

    for (final MapEntry<String, String> header in headers.entries) {
      final String name = header.key.toLowerCase();
      if (name == 'content-length') {
        // curl computes it; a stale value breaks the request.
        continue;
      }
      if (name == 'accept-encoding' && compressed) {
        continue;
      }
      if (name == 'content-type' &&
          hasForm &&
          header.value.toLowerCase().startsWith('multipart/')) {
        // curl sets its own multipart boundary.
        continue;
      }
      parts.add('-H ${_shellQuote('${header.key}: ${header.value}')}');
    }

    String note = '';
    if (hasForm) {
      for (final NetSightFormDataField field
          in request?.formDataFields ?? const <NetSightFormDataField>[]) {
        final String assignment = '${field.name}=${field.value}';
        // `@` / `<` make -F read a local file; --form-string never does.
        final bool literal =
            field.value.startsWith('@') || field.value.startsWith('<');
        final String flag = literal ? '--form-string' : '-F';
        parts.add('$flag ${_shellQuote(assignment)}');
      }
      for (final NetSightFormDataFile file
          in request?.formDataFiles ?? const <NetSightFormDataFile>[]) {
        final String type =
            file.contentType.isEmpty || file.contentType == 'null'
            ? ''
            : ';type=${file.contentType}';
        final field = file.fieldName ?? 'file';
        final name = file.fileName ?? 'file';
        parts.add("-F ${_shellQuote('$field=@$name$type')}");
      }
    } else {
      final dynamic body = request?.body;
      if (NetSightBodyText.isBinary(body)) {
        final int length = NetSightBodyText.binaryLength(body);
        note = ' # binary body ($length bytes) omitted';
      } else if (body is Map || body is List) {
        final String? contentType = NetSightHeaders.value(
          headers,
          'content-type',
        );
        final bool urlEncoded =
            body is Map &&
            (contentType?.toLowerCase().contains(
                  'application/x-www-form-urlencoded',
                ) ??
                false);
        if (!urlEncoded &&
            contentType == null &&
            !visibility.hideRequestHeaders) {
          parts.add("-H ${_shellQuote('Content-Type: application/json')}");
        }
        final String data = urlEncoded
            ? NetSightBodyText.encodeQuery(body)
            : NetSightBodyText.wireText(body);
        parts.add('--data-raw ${_shellQuote(data)}');
      } else {
        final String text = NetSightBodyText.wireText(body);
        if (text.isNotEmpty) {
          parts.add('--data-raw ${_shellQuote(text)}');
        }
      }
    }

    if (compressed) {
      parts.add('--compressed');
    }

    final String url = NetSightCallScrubber.url(call, visibility);
    if (url.isNotEmpty) {
      parts.add(_shellQuote(url));
    }

    return parts.join(' ') + note;
  }

  /// Wraps [value] in single quotes, escaping embedded single quotes. Inside
  /// single quotes the shell interprets nothing, newlines included.
  static String _shellQuote(String value) =>
      "'${value.replaceAll("'", r"'\''")}'";
}
