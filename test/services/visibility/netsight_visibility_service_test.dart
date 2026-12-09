import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/services/visibility/netsight_visibility_service.dart';

NetSightHttpCall _fullCall() {
  return NetSightHttpCall(1)
    ..server = 'secret.example.com'
    ..uri = 'https://secret.example.com/api?token=abc'
    ..endpoint = '/api?token=abc'
    ..client = 'Dio'
    ..tag = 'secret-tag'
    ..request = (NetSightHttpRequest()
      ..size = 42
      ..headers = {
        'Authorization': 'Bearer secret',
        'content-type': 'application/json',
        'COOKIE': 'session=cookie-secret',
      }
      ..contentType = 'application/json'
      ..body = '{"secret":"request-secret"}'
      ..queryParameters = {'token': 'query-secret', 'page': 1}
      ..cookies = [NetSightCookie('session', 'cookie-secret')]
      ..formDataFields = [NetSightFormDataField('password', 'form-secret')]
      ..formDataFiles = [NetSightFormDataFile('report.txt', 'text/plain', 3)])
    ..response = (NetSightHttpResponse()
      ..status = 200
      ..size = 99
      ..headers = {'x-secret': 'response-header-secret'}
      ..body = 'response-secret');
}

void main() {
  group('NetSightVisibilityService', () {
    test('clears every configured request and call section', () {
      final call = _fullCall();
      final service = NetSightVisibilityService(
        visibility: const NetSightVisibilityConfig(
          hideRequestHeaders: true,
          hideRequestQueryParameters: true,
          hideRequestCookies: true,
          hideRequestFormData: true,
          hideRequestBody: true,
          hideServer: true,
          hideClient: true,
          hideTag: true,
        ),
      );

      service.hideCall(call);

      expect(call.server, isEmpty);
      expect(call.uri, isEmpty);
      expect(call.client, isEmpty);
      expect(call.tag, isNull);
      expect(call.request?.headers, isEmpty);
      expect(call.request?.contentType, isNull);
      expect(call.request?.queryParameters, isEmpty);
      expect(call.request?.cookies, isEmpty);
      expect(call.request?.formDataFields, isNull);
      expect(call.request?.formDataFiles, isNull);
      expect(call.request?.body, isNull);
      expect(call.request?.size, 42);
    });

    test('hiding query parameters strips stored URL and endpoint queries', () {
      final call = _fullCall();
      final service = NetSightVisibilityService(
        visibility: const NetSightVisibilityConfig(
          hideRequestQueryParameters: true,
        ),
      );

      service.hideCall(call);

      expect(call.uri, 'https://secret.example.com/api');
      expect(call.endpoint, '/api');
      expect(call.request?.queryParameters, isEmpty);
    });

    test('hiding cookies also drops cookie headers', () {
      final call = _fullCall();
      final service = NetSightVisibilityService(
        visibility: const NetSightVisibilityConfig(hideRequestCookies: true),
      );

      service.hideRequest(call.request!);

      expect(call.request?.cookies, isEmpty);
      expect(call.request?.headers.containsKey('COOKIE'), isFalse);
      expect(call.request?.headers['Authorization'], 'Bearer secret');
    });

    test('clears configured response sections but keeps byte counts', () {
      final response = NetSightHttpResponse()
        ..status = 201
        ..size = 128
        ..headers = {'x-secret': 'secret'}
        ..body = 'secret body';
      final service = NetSightVisibilityService(
        visibility: const NetSightVisibilityConfig(hideResponseBody: true),
      );

      service.hideResponse(response);

      expect(response.body, isNull);
      expect(response.size, 128);
      expect(response.status, 201);
      expect(response.headers?['x-secret'], 'secret');
    });

    test('clears all response sections when configured', () {
      final call = _fullCall();
      final service = NetSightVisibilityService(
        visibility: const NetSightVisibilityConfig(
          hideResponseHeaders: true,
          hideResponseBody: true,
          hideResponseStatus: true,
          hideResponseSize: true,
        ),
      );

      service.hideCall(call);

      expect(call.response?.headers, isEmpty);
      expect(call.response?.body, isNull);
      expect(call.response?.status, isNull);
      expect(call.response?.size, 0);
    });

    test('core discards hidden sections before storing a call', () {
      final core = NetSightCore(
        configuration: NetSightConfiguration(
          showInspectorOnShake: false,
          visibility: const NetSightVisibilityConfig(
            hideRequestBody: true,
            hideResponseHeaders: true,
            hideServer: true,
            hideTag: true,
          ),
        ),
      );
      addTearDown(core.dispose);

      core.tagService.tag(tag: 'secret-tag');
      core.addCall(_fullCall());
      core.addResponse(
        NetSightHttpResponse()
          ..status = 200
          ..size = 7
          ..headers = {'x-secret': 'secret'}
          ..body = 'response body',
        1,
      );

      final call = core.getCalls().single;
      expect(call.server, isEmpty);
      expect(call.uri, isEmpty);
      expect(call.tag, isNull);
      expect(call.request?.body, isNull);
      expect(call.request?.size, 42);
      expect(call.response?.headers, isEmpty);
      expect(call.response?.body, 'response body');
      expect(call.response?.size, 7);
    });
  });
}
