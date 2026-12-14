import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/utils/netsight_body_text.dart';
import 'package:netsight/src/utils/netsight_call_scrubber.dart';
import 'package:netsight/src/utils/netsight_headers.dart';

class _Unencodable {
  @override
  String toString() => 'unencodable!';
}

void main() {
  group('NetSightBodyText.wireText', () {
    test('returns strings as is and null/stream as empty', () {
      expect(NetSightBodyText.wireText('abc'), 'abc');
      expect(NetSightBodyText.wireText(null), '');
      expect(NetSightBodyText.wireText(Stream<int>.empty()), '');
    });

    test('encodes Map/List as compact JSON with toString fallback', () {
      expect(NetSightBodyText.wireText({'a': 1}), '{"a":1}');
      expect(NetSightBodyText.wireText([1, 'x']), '[1,"x"]');
      expect(
        NetSightBodyText.wireText({'o': _Unencodable()}),
        '{"o":"unencodable!"}',
      );
    });

    test('treats byte lists as binary', () {
      expect(NetSightBodyText.isBinary(Uint8List.fromList([1, 2])), isTrue);
      expect(NetSightBodyText.isBinary(<int>[0, 255]), isTrue);
      expect(NetSightBodyText.isBinary(<int>[0, 256]), isFalse);
      expect(NetSightBodyText.isBinary(<int>[-1]), isFalse);
      expect(NetSightBodyText.isBinary(<int>[]), isFalse);
      expect(NetSightBodyText.isBinary(<dynamic>[1, 2]), isFalse);
      expect(NetSightBodyText.wireText(Uint8List(3)), '<binary data, 3 bytes>');
      expect(NetSightBodyText.wireText(Uint8List(0)), '');
      // JSON ints above a byte are a normal list.
      expect(NetSightBodyText.wireText(<int>[1, 1000]), '[1,1000]');
    });

    test('falls back to toString for other objects', () {
      expect(NetSightBodyText.wireText(42), '42');
    });
  });

  group('NetSightBodyText form data', () {
    test('requestPayload ignores empty/placeholder body for form requests', () {
      final request = NetSightHttpRequest()
        ..formDataFields = [NetSightFormDataField('a', '1')];

      request.body = '';
      expect(NetSightBodyText.requestPayload(request), isNull);
      request.body = 'Form data';
      expect(NetSightBodyText.requestPayload(request), isNull);
      request.body = '{"a":1}';
      expect(NetSightBodyText.requestPayload(request), '{"a":1}');

      final plain = NetSightHttpRequest()..body = 'Form data';
      expect(NetSightBodyText.requestPayload(plain), 'Form data');
    });
  });

  group('NetSightHeaders', () {
    test('looks up case-insensitively and unwraps [value]', () {
      expect(
        NetSightHeaders.value({'Content-Type': 'a/b'}, 'content-type'),
        'a/b',
      );
      expect(
        NetSightHeaders.value({'content-type': '[a/b]'}, 'content-type'),
        'a/b',
      );
      expect(NetSightHeaders.value({'x': '1'}, 'content-type'), isNull);
      expect(NetSightHeaders.value(null, 'content-type'), isNull);
      expect(NetSightHeaders.unbracket('[[x]]'), '[x]');
      expect(NetSightHeaders.unbracket('['), '[');
    });
  });

  group('NetSightCallScrubber.url', () {
    NetSightHttpCall call() => NetSightHttpCall(1)
      ..server = 'example.com'
      ..endpoint = '/a'
      ..secure = true
      ..request = NetSightHttpRequest();

    test('hides server and query on request', () {
      final c = call()..uri = 'https://example.com:81/a?x=1#f';
      expect(
        NetSightCallScrubber.url(
          c,
          const NetSightVisibilityConfig(hideRequestQueryParameters: true),
        ),
        'https://example.com:81/a#f',
      );
      expect(
        NetSightCallScrubber.url(
          c,
          const NetSightVisibilityConfig(hideServer: true),
        ),
        '',
      );
    });

    test('rebuilds with scheme and trims duplicate slashes', () {
      final c = call()..server = 'http://example.com/';
      c.request!.queryParameters = {'k': 'v w'};
      expect(
        NetSightCallScrubber.url(c, const NetSightVisibilityConfig()),
        'http://example.com/a?k=v+w',
      );
      c.endpoint = 'b';
      expect(
        NetSightCallScrubber.url(c, const NetSightVisibilityConfig()),
        'http://example.com/b?k=v+w',
      );
      expect(
        NetSightCallScrubber.url(
          c,
          const NetSightVisibilityConfig(hideRequestQueryParameters: true),
        ),
        'http://example.com/b',
      );
    });
  });
}
