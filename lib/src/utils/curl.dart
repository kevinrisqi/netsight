import 'dart:convert';

import 'package:netsight/src/model/netsight_http_call.dart';

class Curl {
  /// Builds Curl command based on [call] instance.
  static String getCurlCommand(NetSightHttpCall call) {
    bool compressed = false;
    final StringBuffer curlCmd = StringBuffer('curl');

    curlCmd.write(' -X ${call.method}');

    for (final MapEntry<String, String> header
        in call.request?.headers.entries ?? []) {
      if (header.key.toLowerCase() == 'accept-encoding' &&
          header.value.toString().toLowerCase() == 'gzip') {
        compressed = true;
      }

      curlCmd.write(' -H "${header.key}: ${header.value}"');
    }

    final String requestBody = _bodyText(call.request?.body);
    if (requestBody.isNotEmpty) {
      // Keep to a single line with ANSI-C quoting (`$'...'`): backslashes and
      // single quotes are escaped so the payload reaches the server verbatim,
      // and line breaks become `\n`.
      final String escaped = requestBody
          .replaceAll(r'\', r'\\')
          .replaceAll("'", r"\'")
          .replaceAll('\n', r'\n');
      curlCmd.write(" --data \$'$escaped'");
    }

    final Map<String, dynamic>? queryParamMap = call.request?.queryParameters;
    int paramCount = queryParamMap?.keys.length ?? 0;
    final StringBuffer queryParams = StringBuffer();

    if (paramCount > 0) {
      queryParams.write('?');
      for (final MapEntry<String, dynamic> queryParam
          in queryParamMap?.entries ?? []) {
        queryParams.write('${queryParam.key}=${queryParam.value}');
        paramCount--;
        if (paramCount > 0) {
          queryParams.write('&');
        }
      }
    }

    if (call.server.isNotEmpty) {
      // If server already has http(s) don't add it again
      if (call.server.contains('http://') || call.server.contains('https://')) {
        // ignore: join_return_with_assignment
        curlCmd.write(
          "${compressed ? " --compressed " : " "}"
          "${"'${call.server}${call.endpoint}$queryParams'"}",
        );
      } else {
        // ignore: join_return_with_assignment
        curlCmd.write(
          "${compressed ? " --compressed " : " "}"
          "${"'${call.secure ? 'https://' : 'http://'}${call.server}${call.endpoint}$queryParams'"}",
        );
      }
    }

    return curlCmd.toString();
  }

  /// Request body as sent on the wire. Already-decoded JSON (`Map`/`List`,
  /// as Dio stores it) is re-encoded as JSON; `toString()` would produce
  /// Dart map syntax (`{key: value}`) that no server accepts.
  static String _bodyText(dynamic body) {
    if (body == null) {
      return '';
    }
    if (body is String) {
      return body;
    }
    if (body is Map || body is List) {
      try {
        return jsonEncode(body, toEncodable: (Object? o) => o.toString());
      } catch (_) {
        return body.toString();
      }
    }
    return body.toString();
  }
}
