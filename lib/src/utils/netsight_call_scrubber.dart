import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/utils/netsight_body_text.dart';

/// Applies [NetSightVisibilityConfig] flags to captured data before it leaves
/// the inspector (share, cURL, TXT and HAR export), so hidden sections never
/// leak. Each method returns a copy; the stored call is left untouched.
class NetSightCallScrubber {
  const NetSightCallScrubber._();

  /// Copy of [request] without the sections hidden by [visibility].
  static NetSightHttpRequest? scrubRequest(
    NetSightHttpRequest? request,
    NetSightVisibilityConfig visibility,
  ) {
    if (request == null) {
      return null;
    }
    final scrubbed = NetSightHttpRequest()
      ..size = request.size
      ..time = request.time
      ..contentType = request.contentType;

    scrubbed.headers = visibility.hideRequestHeaders
        ? <String, String>{}
        : {
            for (final entry in request.headers.entries)
              if (!(visibility.hideRequestCookies &&
                  entry.key.toLowerCase() == 'cookie'))
                entry.key: entry.value,
          };
    scrubbed.cookies = visibility.hideRequestCookies
        ? []
        : List.of(request.cookies);
    scrubbed.queryParameters = visibility.hideRequestQueryParameters
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(request.queryParameters);
    if (!visibility.hideRequestFormData) {
      scrubbed.formDataFields = request.formDataFields;
      scrubbed.formDataFiles = request.formDataFiles;
    }
    scrubbed.body = visibility.hideRequestBody
        ? ''
        : (NetSightBodyText.requestPayload(request) ?? '');
    return scrubbed;
  }

  /// Copy of [response] without the sections hidden by [visibility].
  static NetSightHttpResponse? scrubResponse(
    NetSightHttpResponse? response,
    NetSightVisibilityConfig visibility,
  ) {
    if (response == null) {
      return null;
    }
    return NetSightHttpResponse()
      ..status = visibility.hideResponseStatus ? null : response.status
      ..size = visibility.hideResponseSize ? 0 : response.size
      ..time = response.time
      ..headers = visibility.hideResponseHeaders ? null : response.headers
      ..body = visibility.hideResponseBody ? null : response.body;
  }

  /// Full request URL for [call], honouring [visibility]; '' when the server
  /// is hidden or unknown.
  ///
  /// Uses `call.uri` (real port, encoded query) when available; otherwise the
  /// URL is rebuilt from server, endpoint and query parameters with the query
  /// values URL-encoded and an endpoint that already has a `?` not doubled.
  static String url(
    NetSightHttpCall call,
    NetSightVisibilityConfig visibility,
  ) {
    if (visibility.hideServer) {
      return '';
    }
    if (call.uri.isNotEmpty) {
      return visibility.hideRequestQueryParameters
          ? withoutQuery(call.uri)
          : call.uri;
    }
    final server = call.server;
    if (server.isEmpty) {
      return '';
    }
    final base = server.contains('://')
        ? server
        : '${call.secure ? 'https' : 'http'}://$server';

    var path = call.endpoint;
    String existingQuery = '';
    final questionMark = path.indexOf('?');
    if (questionMark != -1) {
      existingQuery = path.substring(questionMark + 1);
      path = path.substring(0, questionMark);
    }
    final String baseTrimmed = base.endsWith('/') && path.startsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    final String separator =
        path.isNotEmpty && !path.startsWith('/') && !baseTrimmed.endsWith('/')
        ? '/'
        : '';

    final String params = visibility.hideRequestQueryParameters
        ? ''
        : _encodedParams(call.request?.queryParameters);
    final String query = [
      if (!visibility.hideRequestQueryParameters && existingQuery.isNotEmpty)
        existingQuery,
      if (params.isNotEmpty) params,
    ].join('&');
    return '$baseTrimmed$separator$path${query.isEmpty ? '' : '?$query'}';
  }

  /// [value] without its query string (the fragment is kept).
  static String withoutQuery(String value) {
    final queryStart = value.indexOf('?');
    if (queryStart == -1) {
      return value;
    }
    final fragmentStart = value.indexOf('#', queryStart);
    return value.substring(0, queryStart) +
        (fragmentStart == -1 ? '' : value.substring(fragmentStart));
  }

  static String _encodedParams(Map<String, dynamic>? params) =>
      params == null || params.isEmpty
      ? ''
      : NetSightBodyText.encodeQuery(params);
}
