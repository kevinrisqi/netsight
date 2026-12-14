import 'dart:typed_data';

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
        contains("-H 'Authorization: Bearer secret'"),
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
      expect(curl, contains("curl -X 'POST'"));
      expect(curl, isNot(contains('example.com')));
      expect(curl, isNot(contains('secret')));
      expect(curl, isNot(contains('token=abc')));
    });

    test('simpleRequestText pretty-prints a JSON body', () {
      final call = _call();

      expect(
        NetSightCopyUtils.simpleRequestText(call),
        '{\n  "user": {\n    "name": "John"\n  }\n}',
      );
      expect(
        NetSightCopyUtils.simpleRequestBodyKind(call),
        NetSightSimpleBodyKind.json,
      );
    });

    test('simpleRequestText shows query parameters as JSON for a GET', () {
      final call = NetSightHttpCall(9)
        ..method = 'GET'
        ..endpoint = '/api/items'
        ..request = (NetSightHttpRequest()
          ..body = ''
          ..queryParameters = {'page': 2, 'q': 'dart'});

      expect(
        NetSightCopyUtils.simpleRequestText(call),
        '{\n  "page": 2,\n  "q": "dart"\n}',
      );
      expect(
        NetSightCopyUtils.simpleRequestBodyKind(call),
        NetSightSimpleBodyKind.json,
      );
    });

    test('simpleRequestText is empty when there is no body or query', () {
      final call = NetSightHttpCall(10)
        ..method = 'GET'
        ..endpoint = '/api/items'
        ..request = (NetSightHttpRequest()
          ..body = ''
          ..queryParameters = {});

      expect(NetSightCopyUtils.simpleRequestText(call), isEmpty);
      expect(
        NetSightCopyUtils.simpleRequestBodyKind(call),
        NetSightSimpleBodyKind.none,
      );
    });

    test('simpleRequestText falls back to query params when body hidden', () {
      final call = _call();
      const visibility = NetSightVisibilityConfig(hideRequestBody: true);

      expect(
        NetSightCopyUtils.simpleRequestText(call, visibility: visibility),
        '{\n  "token": "abc",\n  "page": 2\n}',
      );
    });

    test('simple texts are empty when the body is hidden', () {
      final call = _call();

      expect(
        NetSightCopyUtils.simpleRequestText(
          call,
          visibility: const NetSightVisibilityConfig(
            hideRequestBody: true,
            hideRequestQueryParameters: true,
            hideRequestFormData: true,
          ),
        ),
        isEmpty,
      );
      expect(
        NetSightCopyUtils.simpleResponseText(
          call,
          visibility: const NetSightVisibilityConfig(hideResponseBody: true),
        ),
        isEmpty,
      );
    });

    test('simpleResponseText pretty-prints a JSON body', () {
      final call = _call();

      expect(
        NetSightCopyUtils.simpleResponseText(call),
        '{\n  "ok": true\n}',
      );
      expect(
        NetSightCopyUtils.simpleResponseBodyKind(call),
        NetSightSimpleBodyKind.json,
      );
    });

    test('simpleResponseText returns plain text for non-JSON bodies', () {
      final call = NetSightHttpCall(11)
        ..response = (NetSightHttpResponse()..body = 'plain text body');

      expect(NetSightCopyUtils.simpleResponseText(call), 'plain text body');
      expect(
        NetSightCopyUtils.simpleResponseBodyKind(call),
        NetSightSimpleBodyKind.text,
      );
    });

    test('simpleResponseText is empty for an empty body', () {
      final call = NetSightHttpCall(12)
        ..response = (NetSightHttpResponse()..body = '');

      expect(NetSightCopyUtils.simpleResponseText(call), isEmpty);
      expect(
        NetSightCopyUtils.simpleResponseBodyKind(call),
        NetSightSimpleBodyKind.none,
      );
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

    test('pretty-prints already-decoded Map/List bodies vertically', () {
      final call = _call()
        ..response!.body = <String, dynamic>{
          'data': [
            {'id': 'ep-1', 'subtitles': <dynamic>[], 'price': 0},
          ],
        };

      final raw = NetSightCopyUtils.simpleResponseRawText(call);
      expect(raw, isNot(contains('{data:')));

      final pretty = prettyPrintSimpleText(raw);
      expect(
        pretty,
        '{\n'
        '  "data": [\n'
        '    {\n'
        '      "id": "ep-1",\n'
        '      "subtitles": [],\n'
        '      "price": 0\n'
        '    }\n'
        '  ]\n'
        '}',
      );
      expect(
        NetSightCopyUtils.simpleBodyKindForText(pretty),
        NetSightSimpleBodyKind.json,
      );
    });

    group('form data and binary bodies', () {
      NetSightHttpCall formCall(dynamic body) {
        return NetSightHttpCall(9)
          ..method = 'POST'
          ..request = (NetSightHttpRequest()
            ..body = body
            ..queryParameters = {'q': '1'}
            ..formDataFields = [NetSightFormDataField('name', 'John')]
            ..formDataFiles = [NetSightFormDataFile(null, 'image/png', 4)]);
      }

      test('form data wins over an empty or placeholder body', () {
        for (final body in ['', 'Form data']) {
          final call = formCall(body);
          call.request!.queryParameters = {};
          const expected = 'name: John\n(unnamed): image/png / 4 B';

          expect(NetSightCopyUtils.simpleRequestText(call), expected);
          expect(NetSightCopyUtils.simpleRequestRawText(call), expected);
          expect(NetSightCopyUtils.requestBody(call), isEmpty);
          expect(
            NetSightCopyUtils.simpleRequestBodyKind(call),
            NetSightSimpleBodyKind.text,
          );
        }
      });

      test('a real body still wins over form data', () {
        expect(
          NetSightCopyUtils.simpleRequestText(formCall('{"a":1}')),
          '{\n  "a": 1\n}',
        );
      });

      test('prints (unnamed) instead of null for nameless files', () {
        expect(
          NetSightCopyUtils.requestFormData(formCall('')),
          isNot(contains('null')),
        );
      });

      test('binary bodies show a placeholder in every text surface', () {
        final bytes = Uint8List.fromList(List<int>.filled(1000, 7));
        final call = NetSightHttpCall(1)
          ..request = (NetSightHttpRequest()..body = bytes)
          ..response = (NetSightHttpResponse()..body = bytes);

        for (final text in [
          NetSightCopyUtils.requestBody(call),
          NetSightCopyUtils.responseBody(call),
          NetSightCopyUtils.simpleRequestText(call),
          NetSightCopyUtils.simpleRequestRawText(call),
          NetSightCopyUtils.simpleResponseText(call),
          NetSightCopyUtils.simpleResponseRawText(call),
        ]) {
          expect(text, '<binary data, 1000 bytes>');
        }
        expect(
          NetSightCopyUtils.simpleBodyKindForText(
            NetSightCopyUtils.simpleResponseText(call),
          ),
          NetSightSimpleBodyKind.text,
        );
      });
    });
  });
}
