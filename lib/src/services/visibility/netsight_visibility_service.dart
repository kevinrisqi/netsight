import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';

/// Removes sections marked as hidden before a call reaches storage.
class NetSightVisibilityService {
  const NetSightVisibilityService({required this._visibility});

  final NetSightVisibilityConfig _visibility;

  /// Hides configured sections of [call], including its request and, when
  /// already available, its response.
  void hideCall(NetSightHttpCall call) {
    if (_visibility.hideServer) {
      call
        ..server = ''
        ..uri = '';
    }
    if (_visibility.hideClient) {
      call.client = '';
    }
    if (_visibility.hideTag) {
      call.tag = null;
    }

    final NetSightHttpRequest? request = call.request;
    if (request != null) {
      hideRequest(request, call: call);
    }
    final NetSightHttpResponse? response = call.response;
    if (response != null) {
      hideResponse(response);
    }
  }

  /// Hides configured sections of [request]. Byte counts are preserved.
  void hideRequest(NetSightHttpRequest request, {NetSightHttpCall? call}) {
    if (_visibility.hideRequestHeaders) {
      request
        ..headers = <String, String>{}
        ..contentType = null;
    }
    if (_visibility.hideRequestQueryParameters) {
      request.queryParameters = <String, dynamic>{};
      if (call != null) {
        call
          ..uri = _withoutQuery(call.uri)
          ..endpoint = _withoutQuery(call.endpoint);
      }
    }
    if (_visibility.hideRequestCookies) {
      request.cookies = [];
      request.headers = {
        for (final entry in request.headers.entries)
          if (entry.key.toLowerCase() != 'cookie') entry.key: entry.value,
      };
    }
    if (_visibility.hideRequestFormData) {
      request
        ..formDataFields = null
        ..formDataFiles = null;
    }
    if (_visibility.hideRequestBody) {
      request.body = null;
    }
  }

  /// Hides configured sections of [response]. Byte counts are preserved unless
  /// the response size itself is hidden.
  void hideResponse(NetSightHttpResponse response) {
    if (_visibility.hideResponseHeaders) {
      response.headers = <String, String>{};
    }
    if (_visibility.hideResponseBody) {
      response.body = null;
    }
    if (_visibility.hideResponseStatus) {
      response.status = null;
    }
    if (_visibility.hideResponseSize) {
      response.size = 0;
    }
  }

  String _withoutQuery(String value) {
    final queryStart = value.indexOf('?');
    if (queryStart == -1) {
      return value;
    }
    final fragmentStart = value.indexOf('#', queryStart);
    return value.substring(0, queryStart) +
        (fragmentStart == -1 ? '' : value.substring(fragmentStart));
  }
}
