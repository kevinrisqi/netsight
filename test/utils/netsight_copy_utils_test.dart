import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/utils/netsight_copy_utils.dart';

NetSightHttpCall _call() {
  return NetSightHttpCall(7)
    ..method = 'POST'
    ..server = 'example.com'
    ..uri = 'https://example.com:8443/api/items?token=abc&page=2'
    ..endpoint = '/api/items'
    ..secure = true
    ..request = (NetSightHttpRequest()
      ..headers = {
        'Authorization': 'Bearer secret',
        'Content-Type': 'application/json',
      }
      ..queryParameters = {'token': 'abc', 'page': 2}
      ..body = '{"user":{"name":"John"}}'
      ..cookies = [NetSightCookie('session', 'xyz')]
      ..formDataFields = [NetSightFormDataField('password', 'secret')])
    ..response = (NetSightHttpResponse()
      ..status = 201
      ..headers = {'content-type': 'application/json'}
      ..body = '{"ok":true}');
}

void main() {
  group('NetSightCopyUtils', () {
    test('builds URLs including an explicit port', () {
      final call = _call();

      expect(
        NetSightCopyUtils.fullUrl(call),
        'https://example.com:8443/api/items?token=abc&page=2',
      );
      expect(NetSightCopyUtils.baseUrl(call), 'https://example.com:8443');
      expect(NetSightCopyUtils.endpoint(call), '/api/items?token=abc&page=2');
      expect(
        NetSightCopyUtils.methodAndUrl(call),
        'POST https://example.com:8443/api/items?token=abc&page=2',
      );
    });

    test('pretty-prints JSON bodies', () {
      final call = _call();

      expect(
        NetSightCopyUtils.requestBody(call),
        contains('\n  "user": {\n    "name": "John"'),
      );
      expect(NetSightCopyUtils.responseBody(call), contains('\n  "ok": true'));
    });

    test('builds all section payloads', () {
      final call = _call();

      expect(
        NetSightCopyUtils.requestHeaders(call),
        contains('Authorization: Bearer secret'),
      );
      expect(
        NetSightCopyUtils.requestQueryParameters(call),
        contains('token: abc'),
      );
      expect(NetSightCopyUtils.requestCookies(call), contains('session=xyz'));
      expect(
        NetSightCopyUtils.requestFormData(call),
        contains('password: secret'),
      );
      expect(
        NetSightCopyUtils.responseHeaders(call),
        contains('content-type: application/json'),
      );
      expect(NetSightCopyUtils.response(call), contains('201'));
      expect(NetSightCopyUtils.wholeCall(call), contains('POST https://'));
      expect(
        NetSightCopyUtils.curl(call),
        contains("-H \"Authorization: Bearer secret\""),
      );
    });

    test('omits every hidden section from copied text', () {
      final call = _call();
      const visibility = NetSightVisibilityConfig(
        hideServer: true,
        hideRequestHeaders: true,
        hideRequestQueryParameters: true,
        hideRequestCookies: true,
        hideRequestFormData: true,
        hideRequestBody: true,
        hideResponseHeaders: true,
        hideResponseBody: true,
        hideResponseStatus: true,
      );

      expect(NetSightCopyUtils.fullUrl(call, visibility: visibility), isEmpty);
      expect(NetSightCopyUtils.baseUrl(call, visibility: visibility), isEmpty);
      expect(
        NetSightCopyUtils.endpoint(call, visibility: visibility),
        '/api/items',
      );
      expect(
        NetSightCopyUtils.methodAndUrl(call, visibility: visibility),
        'POST',
      );
      expect(
        NetSightCopyUtils.requestHeaders(call, visibility: visibility),
        isEmpty,
      );
      expect(
        NetSightCopyUtils.requestQueryParameters(call, visibility: visibility),
        isEmpty,
      );
      expect(
        NetSightCopyUtils.requestCookies(call, visibility: visibility),
        isEmpty,
      );
      expect(
        NetSightCopyUtils.requestFormData(call, visibility: visibility),
        isEmpty,
      );
      expect(
        NetSightCopyUtils.requestBody(call, visibility: visibility),
        isEmpty,
      );
      expect(
        NetSightCopyUtils.responseHeaders(call, visibility: visibility),
        isEmpty,
      );
      expect(
        NetSightCopyUtils.responseBody(call, visibility: visibility),
        isEmpty,
      );
      expect(NetSightCopyUtils.response(call, visibility: visibility), isEmpty);
      expect(NetSightCopyUtils.request(call, visibility: visibility), 'POST');
      expect(NetSightCopyUtils.wholeCall(call, visibility: visibility), 'POST');

      final curl = NetSightCopyUtils.curl(call, visibility: visibility);
      expect(curl, contains('curl -X POST'));
      expect(curl, isNot(contains('example.com')));
      expect(curl, isNot(contains('secret')));
      expect(curl, isNot(contains('token=abc')));
    });

    test('omits only the hidden response body', () {
      final call = _call();
      const visibility = NetSightVisibilityConfig(hideResponseBody: true);

      expect(
        NetSightCopyUtils.responseBody(call, visibility: visibility),
        isEmpty,
      );
      expect(
        NetSightCopyUtils.responseHeaders(call, visibility: visibility),
        contains('content-type'),
      );
      expect(
        NetSightCopyUtils.wholeCall(call, visibility: visibility),
        isNot(contains('"ok"')),
      );
    });
  });
}
