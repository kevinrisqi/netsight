import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/utils/curl.dart';

NetSightHttpCall _call(dynamic body, {Map<String, String>? headers}) {
  return NetSightHttpCall(1)
    ..method = 'POST'
    ..server = 'example.com'
    ..endpoint = '/api/items'
    ..secure = true
    ..request = (NetSightHttpRequest()
      ..headers = headers ?? <String, String>{}
      ..body = body);
}

void main() {
  group('Curl.getCurlCommand', () {
    test('encodes an already-decoded Map body as JSON', () {
      final cmd = Curl.getCurlCommand(
        _call(<String, dynamic>{
          'name': 'John',
          'tags': ['a', 'b'],
          'age': 30,
        }),
      );

      expect(
        cmd,
        contains(
          r'''--data-raw '{"name":"John","tags":["a","b"],"age":30}' ''',
        ),
      );
      expect(cmd, isNot(contains('{name:')));
    });

    test('encodes an already-decoded List body as JSON', () {
      final cmd = Curl.getCurlCommand(
        _call([
          {'id': 1},
        ]),
      );

      expect(cmd, contains(r'''--data-raw '[{"id":1}]' '''));
    });

    test('adds a JSON content type to a decoded body without one', () {
      final cmd = Curl.getCurlCommand(_call({'a': 1}));
      expect(cmd, contains("-H 'Content-Type: application/json'"));

      final withType = Curl.getCurlCommand(
        _call({'a': 1}, headers: {'content-type': 'application/vnd.api+json'}),
      );
      expect(withType, isNot(contains('Content-Type: application/json')));
      expect(withType, contains("-H 'content-type: application/vnd.api+json'"));
    });

    test('url-encodes a Map body sent as x-www-form-urlencoded', () {
      final cmd = Curl.getCurlCommand(
        _call(
          {'q': 'a b&c', 'n': 2},
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        ),
      );

      expect(cmd, contains("--data-raw 'q=a+b%26c&n=2'"));
    });

    test('single-quotes strings, escaping quotes and keeping newlines', () {
      final cmd = Curl.getCurlCommand(_call('{"msg":"it\'s"}\nend'));

      expect(cmd, contains("--data-raw '{\"msg\":\"it'\\''s\"}\nend'"));
      expect(cmd, isNot(contains(r'$')));
    });

    test('does not let a body starting with @ read a local file', () {
      final cmd = Curl.getCurlCommand(_call('@/etc/passwd'));

      expect(cmd, contains("--data-raw '@/etc/passwd'"));
      expect(cmd, isNot(contains('--data ')));
    });

    test('quotes method, headers and url against shell injection', () {
      final call = _call('x', headers: {'X-Evil': "a'; rm -rf / #"})
        ..method = "GET'; echo pwned; '"
        ..uri = "https://example.com/p?q=it's";
      final cmd = Curl.getCurlCommand(call);

      expect(cmd, contains("-X 'GET'\\''; echo pwned; '\\'''"));
      expect(cmd, contains("-H 'X-Evil: a'\\''; rm -rf / #'"));
      expect(cmd, endsWith("'https://example.com/p?q=it'\\''s'"));
    });

    test('omits --data when there is no body', () {
      expect(Curl.getCurlCommand(_call(null)), isNot(contains('--data')));
      expect(Curl.getCurlCommand(_call('')), isNot(contains('--data')));
    });

    test('prefers call.uri (real port, encoded query) when available', () {
      final call = _call(null)
        ..uri = 'https://example.com:8443/api/items?a=b%20c';
      call.request!.queryParameters = {'a': 'b c'};

      expect(
        Curl.getCurlCommand(call),
        endsWith("'https://example.com:8443/api/items?a=b%20c'"),
      );
    });

    test('rebuilds the url encoding query values', () {
      final call = _call(null)
        ..method = 'GET'
        ..server = 'http://example.com'
        ..secure = false;
      call.request!.queryParameters = {
        'q': 'a b&c',
        'ids': [1, 2],
      };

      expect(
        Curl.getCurlCommand(call),
        endsWith("'http://example.com/api/items?q=a+b%26c&ids=1&ids=2'"),
      );
    });

    test('does not double the ? when the endpoint already has a query', () {
      final call = _call(null)..endpoint = '/api/items?x=1';
      call.request!.queryParameters = {'y': '2'};

      expect(
        Curl.getCurlCommand(call),
        endsWith("'https://example.com/api/items?x=1&y=2'"),
      );
    });

    test('emits -F per form field and file, without the boundary header', () {
      final call = _call(
        '',
        headers: {
          'Content-Type': 'multipart/form-data; boundary=--dio-boundary',
        },
      );
      call.request!
        ..formDataFields = [
          NetSightFormDataField('name', "O'Neil"),
          NetSightFormDataField('note', '@secret.txt'),
        ]
        ..formDataFiles = [
          NetSightFormDataFile('a.png', 'image/png', 12),
          NetSightFormDataFile(null, 'null', 1),
        ];
      final cmd = Curl.getCurlCommand(call);

      expect(cmd, contains("-F 'name=O'\\''Neil'"));
      expect(cmd, contains("--form-string 'note=@secret.txt'"));
      expect(cmd, contains("-F 'file=@a.png;type=image/png'"));
      expect(cmd, contains("-F 'file=@file'"));
      expect(cmd, isNot(contains('--data')));
      expect(cmd.toLowerCase(), isNot(contains('content-type')));
    });

    test('uses the captured multipart field name for files', () {
      final call = _call('');
      call.request!.formDataFiles = [
        NetSightFormDataFile('a.png', 'image/png', 12, fieldName: 'avatar'),
      ];
      final cmd = Curl.getCurlCommand(call);

      expect(cmd, contains("-F 'avatar=@a.png;type=image/png'"));
    });

    test('treats the legacy Form data placeholder body as form data', () {
      final call = _call('Form data');
      call.request!.formDataFields = [NetSightFormDataField('a', '1')];
      final cmd = Curl.getCurlCommand(call);

      expect(cmd, contains("-F 'a=1'"));
      expect(cmd, isNot(contains('--data')));
    });

    test('uses --compressed and drops Accept-Encoding for gzip/deflate/br', () {
      for (final encoding in ['gzip', 'gzip, deflate, br', 'BR']) {
        final cmd = Curl.getCurlCommand(
          _call(null, headers: {'accept-encoding': encoding}),
        );
        expect(cmd, contains('--compressed'), reason: encoding);
        expect(cmd.toLowerCase(), isNot(contains('accept-encoding')));
      }

      final identity = Curl.getCurlCommand(
        _call(null, headers: {'Accept-Encoding': 'identity'}),
      );
      expect(identity, isNot(contains('--compressed')));
      expect(identity, contains("-H 'Accept-Encoding: identity'"));
    });

    test('drops a stale Content-Length header', () {
      final cmd = Curl.getCurlCommand(
        _call('x', headers: {'Content-Length': '999'}),
      );
      expect(cmd.toLowerCase(), isNot(contains('content-length')));
    });

    test('uses -I for HEAD and GET for an empty method', () {
      final head = Curl.getCurlCommand(_call(null)..method = 'HEAD');
      expect(head, startsWith('curl -I '));
      expect(head, isNot(contains('-X')));

      expect(
        Curl.getCurlCommand(_call(null)..method = ''),
        startsWith("curl -X 'GET' "),
      );
    });

    test('omits binary bodies and notes it', () {
      final cmd = Curl.getCurlCommand(
        _call(Uint8List.fromList([0, 1, 2, 255])),
      );

      expect(cmd, isNot(contains('--data')));
      expect(cmd, isNot(contains('Instance of')));
      expect(cmd, endsWith(' # binary body (4 bytes) omitted'));
    });

    test('omits stream bodies without garbage', () {
      final cmd = Curl.getCurlCommand(_call(Stream<List<int>>.empty()));

      expect(cmd, isNot(contains('--data')));
      expect(cmd, isNot(contains('Instance of')));
    });

    test('honours visibility flags', () {
      final call = _call(
        '{"a":1}',
        headers: {'Authorization': 'Bearer secret', 'Cookie': 'sid=1'},
      )..uri = 'https://example.com/api/items?token=abc';
      call.request!.queryParameters = {'token': 'abc'};

      final noHeaders = Curl.getCurlCommand(
        call,
        visibility: const NetSightVisibilityConfig(hideRequestHeaders: true),
      );
      expect(noHeaders, isNot(contains('secret')));
      expect(noHeaders, isNot(contains('sid=1')));

      final noBody = Curl.getCurlCommand(
        call,
        visibility: const NetSightVisibilityConfig(hideRequestBody: true),
      );
      expect(noBody, isNot(contains('--data')));

      final noQuery = Curl.getCurlCommand(
        call,
        visibility: const NetSightVisibilityConfig(
          hideRequestQueryParameters: true,
        ),
      );
      expect(noQuery, isNot(contains('token')));

      final noCookies = Curl.getCurlCommand(
        call,
        visibility: const NetSightVisibilityConfig(hideRequestCookies: true),
      );
      expect(noCookies, isNot(contains('sid=1')));
      expect(noCookies, contains('Authorization'));

      final noServer = Curl.getCurlCommand(
        call,
        visibility: const NetSightVisibilityConfig(hideServer: true),
      );
      expect(noServer, isNot(contains('example.com')));
    });
  });
}
