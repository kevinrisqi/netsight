import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/export/har_exporter.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../mock/build_context_mock.dart';

NetSightHttpCall _call({
  dynamic body,
  Map<String, String>? headers,
  dynamic responseBody,
  Map<String, String>? responseHeaders,
  int? status = 200,
}) {
  return NetSightHttpCall(1)
    ..loading = false
    ..method = 'POST'
    ..server = 'example.com'
    ..uri = 'https://example.com/api/items?a=1'
    ..endpoint = '/api/items'
    ..secure = true
    ..duration = 12
    ..request = (NetSightHttpRequest()
      ..headers = headers ?? <String, String>{}
      ..queryParameters = {'a': 1}
      ..body = body ?? ''
      ..contentType = null)
    ..response = (NetSightHttpResponse()
      ..status = status
      ..headers = responseHeaders
      ..body = responseBody);
}

Future<Map<String, dynamic>> _export(
  List<NetSightHttpCall> calls, {
  NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  HarExporter? exporter,
}) async {
  final text = await (exporter ?? HarExporter()).generate(
    context: BuildContextMock(),
    calls: calls,
    visibility: visibility,
  );
  return jsonDecode(text) as Map<String, dynamic>;
}

Map<String, dynamic> _entry(Map<String, dynamic> har, [int index = 0]) =>
    ((har['log'] as Map)['entries'] as List)[index] as Map<String, dynamic>;

/// Asserts the HAR 1.2 required fields (http://www.softwareishard.com/blog/har-12-spec/).
void _expectValidHar(Map<String, dynamic> har) {
  final log = har['log'] as Map<String, dynamic>;
  expect(log['version'], '1.2');
  expect(
    log['creator'],
    allOf(
      containsPair('name', isA<String>()),
      containsPair('version', isA<String>()),
    ),
  );
  for (final raw in log['entries'] as List) {
    final entry = raw as Map<String, dynamic>;
    for (final key in [
      'startedDateTime',
      'time',
      'request',
      'response',
      'cache',
      'timings',
    ]) {
      expect(entry, contains(key), reason: 'entry.$key');
    }
    expect(DateTime.tryParse(entry['startedDateTime'] as String), isNotNull);
    expect(entry['time'], isA<num>());

    final request = entry['request'] as Map<String, dynamic>;
    expect(request['method'], isA<String>());
    expect(request['url'], isA<String>());
    expect(request['httpVersion'], isA<String>());
    expect(request['cookies'], isA<List>());
    expect(request['headers'], isA<List>());
    expect(request['queryString'], isA<List>());
    expect(request['headersSize'], isA<int>());
    expect(request['bodySize'], isA<int>());
    for (final header in request['headers'] as List) {
      expect(header, allOf(contains('name'), contains('value')));
    }
    if (request.containsKey('postData')) {
      final postData = request['postData'] as Map<String, dynamic>;
      expect(postData['mimeType'], isA<String>());
      expect(postData['mimeType'], isNotEmpty);
      expect(
        postData.containsKey('text') || postData.containsKey('params'),
        isTrue,
      );
      expect(
        postData.containsKey('text') && postData.containsKey('params'),
        isFalse,
        reason: 'text and params are mutually exclusive',
      );
    }

    final response = entry['response'] as Map<String, dynamic>;
    expect(response['status'], isA<int>());
    expect(response['status'], greaterThanOrEqualTo(0));
    expect(response['statusText'], isA<String>());
    expect(response['httpVersion'], isA<String>());
    expect(response['cookies'], isA<List>());
    expect(response['headers'], isA<List>());
    expect(response['redirectURL'], isA<String>());
    expect(response['headersSize'], isA<int>());
    expect(response['bodySize'], isA<int>());
    final content = response['content'] as Map<String, dynamic>;
    expect(content['size'], isA<int>());
    expect(content['mimeType'], isA<String>());

    final timings = entry['timings'] as Map<String, dynamic>;
    for (final key in ['send', 'wait', 'receive']) {
      expect(timings[key], isA<num>(), reason: 'timings.$key');
    }
  }
}

void main() {
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'NetSight',
      packageName: 'pl.hasoft.netsight',
      version: '1.0',
      buildNumber: '1',
      buildSignature: 'sig',
    );
  });

  group('HarExporter', () {
    test('produces a valid HAR 1.2 document', () async {
      final har = await _export([
        _call(
          body: '{"a":1}',
          headers: {'Content-Type': 'application/json'},
          responseBody: '{"ok":true}',
          responseHeaders: {'content-type': 'application/json'},
        ),
        _call(status: null),
      ]);

      _expectValidHar(har);
      expect(((har['log'] as Map)['creator'] as Map)['version'], '1.0');
      final entry = _entry(har);
      expect(entry['request']['url'], 'https://example.com/api/items?a=1');
      expect(entry['request']['queryString'], [
        {'name': 'a', 'value': '1'},
      ]);
      expect(entry['response']['statusText'], 'OK');
    });

    test('has no entries for an empty list', () async {
      final har = await _export([]);
      _expectValidHar(har);
      expect((har['log'] as Map)['entries'], isEmpty);
    });

    test('omits postData when there is no body', () async {
      final har = await _export([_call(), _call(body: null)]);

      for (var i = 0; i < 2; i++) {
        expect(
          (_entry(har, i)['request'] as Map).containsKey('postData'),
          isFalse,
        );
      }
      _expectValidHar(har);
    });

    test('maps text and JSON bodies to postData.text', () async {
      final har = await _export([
        _call(body: {'a': 1}, headers: {'content-type': 'application/json'}),
        _call(body: 'plain'),
      ]);

      expect(_entry(har)['request']['postData'], {
        'mimeType': 'application/json',
        'text': '{"a":1}',
      });
      expect(_entry(har, 1)['request']['postData'], {
        'mimeType': 'application/octet-stream',
        'text': 'plain',
      });
    });

    test(
      'falls back to octet-stream for a null / empty content type',
      () async {
        for (final type in [null, '', 'null']) {
          final call = _call(body: 'x');
          call.request!.contentType = type;
          final har = await _export([call]);
          expect(
            _entry(har)['request']['postData']['mimeType'],
            'application/octet-stream',
            reason: '$type',
          );
        }
      },
    );

    test('maps form-urlencoded bodies to postData.params', () async {
      final har = await _export([
        _call(
          body: 'a=1&b=x%20y&c',
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        ),
        _call(
          body: {
            'k': 'v w',
            'l': [1, 2],
          },
          headers: {'content-type': 'application/x-www-form-urlencoded'},
        ),
      ]);

      expect(_entry(har)['request']['postData'], {
        'mimeType': 'application/x-www-form-urlencoded',
        'params': [
          {'name': 'a', 'value': '1'},
          {'name': 'b', 'value': 'x y'},
          {'name': 'c', 'value': ''},
        ],
      });
      expect(_entry(har, 1)['request']['postData']['params'], [
        {'name': 'k', 'value': 'v w'},
        {'name': 'l', 'value': '1'},
        {'name': 'l', 'value': '2'},
      ]);
      _expectValidHar(har);
    });

    test('maps multipart form data to params with file info', () async {
      final call = _call(
        headers: {'Content-Type': 'multipart/form-data; boundary=x'},
      );
      call.request!
        ..formDataFields = [NetSightFormDataField('name', 'John')]
        ..formDataFiles = [
          NetSightFormDataFile('a.png', 'image/png', 3),
          NetSightFormDataFile(null, 'null', 3),
        ];
      // Legacy adapter stored the literal placeholder as body.
      final legacy = _call(body: 'Form data');
      legacy.request!.formDataFields = [NetSightFormDataField('n', 'v')];

      final har = await _export([call, legacy]);

      expect(_entry(har)['request']['postData'], {
        'mimeType': 'multipart/form-data; boundary=x',
        'params': [
          {'name': 'name', 'value': 'John'},
          {'name': 'file', 'fileName': 'a.png', 'contentType': 'image/png'},
          {'name': 'file'},
        ],
      });
      expect(_entry(har, 1)['request']['postData'], {
        'mimeType': 'multipart/form-data',
        'params': [
          {'name': 'n', 'value': 'v'},
        ],
      });
      _expectValidHar(har);
    });

    test('emits a placeholder for binary request bodies', () async {
      final har = await _export([
        _call(body: Uint8List.fromList([1, 2, 3])),
      ]);

      expect(
        _entry(har)['request']['postData']['text'],
        '<binary data, 3 bytes>',
      );
    });

    test('encodes binary response bodies as base64', () async {
      final har = await _export([
        _call(
          responseBody: Uint8List.fromList([0, 255, 10]),
          responseHeaders: {'Content-Type': 'image/png'},
        ),
      ]);

      expect(_entry(har)['response']['content'], {
        'size': 3,
        'mimeType': 'image/png',
        'text': base64Encode([0, 255, 10]),
        'encoding': 'base64',
      });
    });

    test('content.size is the utf8 byte length of the emitted text', () async {
      final har = await _export([
        _call(responseBody: {'k': 'héllo €'}),
        _call(responseBody: null),
      ]);

      final content = _entry(har)['response']['content'] as Map;
      expect(content['text'], '{"k":"héllo €"}');
      expect(content['size'], utf8.encode(content['text'] as String).length);
      expect(content['mimeType'], 'application/json');
      expect(_entry(har, 1)['response']['content']['size'], 0);
      expect(
        _entry(har, 1)['response']['content']['mimeType'],
        'application/octet-stream',
      );
    });

    test('looks up content-type and location case-insensitively', () async {
      final har = await _export([
        _call(
          status: 302,
          responseBody: 'x',
          responseHeaders: {
            'Content-Type': 'text/html',
            'LOCATION': 'https://example.com/next',
          },
        ),
        _call(
          responseBody: 'x',
          responseHeaders: {
            'content-type': '[text/plain]',
            'location': '[/old]',
          },
        ),
      ]);

      expect(_entry(har)['response']['content']['mimeType'], 'text/html');
      expect(
        _entry(har)['response']['redirectURL'],
        'https://example.com/next',
      );
      expect(_entry(har)['response']['statusText'], 'Found');
      expect(_entry(har, 1)['response']['content']['mimeType'], 'text/plain');
      expect(_entry(har, 1)['response']['redirectURL'], '/old');
    });

    test('maps status codes: full text map, -1 and null become 0', () async {
      final har = await _export([
        _call(status: 418),
        _call(status: 503),
        _call(status: -1),
        _call(status: null),
        _call(status: 299),
      ]);

      expect(_entry(har)['response']['statusText'], "I'm a teapot");
      expect(_entry(har, 1)['response']['statusText'], 'Service Unavailable');
      expect(_entry(har, 2)['response']['status'], 0);
      expect(_entry(har, 3)['response']['status'], 0);
      expect(_entry(har, 4)['response']['statusText'], '');
      _expectValidHar(har);
    });

    test('honours visibility flags', () async {
      final call = _call(
        body: '{"secret":1}',
        headers: {'Authorization': 'Bearer top', 'Cookie': 'sid=1'},
        responseBody: '{"resp":1}',
        responseHeaders: {'Set-Cookie': 'a=b'},
      );
      call.request!.cookies = [NetSightCookie('sid', '1')];

      final all = jsonEncode(
        await _export(
          [call],
          visibility: const NetSightVisibilityConfig(
            hideRequestHeaders: true,
            hideRequestQueryParameters: true,
            hideRequestCookies: true,
            hideRequestBody: true,
            hideResponseHeaders: true,
            hideResponseBody: true,
            hideResponseStatus: true,
            hideServer: true,
          ),
        ),
      );
      for (final leaked in [
        'top',
        'sid',
        'secret',
        r'{\"resp\"',
        'Set-Cookie',
        'example.com',
        'a=1',
      ]) {
        expect(all, isNot(contains(leaked)), reason: leaked);
      }
      expect(
        (_entry(jsonDecode(all) as Map<String, dynamic>)['response']
            as Map)['status'],
        0,
      );

      // Without flags the same data is present.
      final visible = jsonEncode(await _export([call]));
      for (final present in [
        'top',
        'sid',
        'secret',
        r'{\"resp\"',
        'example.com',
      ]) {
        expect(visible, contains(present), reason: present);
      }
    });

    test(
      'hiding only cookies drops the Cookie header but keeps the rest',
      () async {
        final call = _call(
          headers: {'Authorization': 'Bearer top', 'cookie': 'sid=1'},
        );
        final har = await _export(
          [call],
          visibility: const NetSightVisibilityConfig(hideRequestCookies: true),
        );

        expect(_entry(har)['request']['headers'], [
          {'name': 'Authorization', 'value': 'Bearer top'},
        ]);
      },
    );

    test('generates in a background isolate for large histories', () async {
      final calls = [for (var i = 0; i < 5; i++) _call(body: '{"i":$i}')];
      final viaIsolate = await _export(
        calls,
        exporter: HarExporter(isolateThreshold: 1),
      );
      final inPlace = await _export(
        calls,
        exporter: HarExporter(isolateThreshold: 1000),
      );

      expect(viaIsolate, inPlace);
      expect(((viaIsolate['log'] as Map)['entries'] as List), hasLength(5));
    });

    test(
      'falls back to in-place generation when calls are not sendable',
      () async {
        final call = _call(body: 'x', responseBody: 'y');
        call.request!.body = StreamController<int>().stream;
        call.response!.body = (() => 1); // closures cannot cross isolates
        final har = await _export([
          call,
        ], exporter: HarExporter(isolateThreshold: 0));

        _expectValidHar(har);
      },
    );
  });
}
