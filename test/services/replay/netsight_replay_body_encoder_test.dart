import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/src/services/replay/replay_body_encoder.dart';

void main() {
  String? encode(dynamic body, {String? contentType}) {
    final bytes = NetSightReplayBodyEncoder.encode(
      body,
      contentType: contentType,
    );
    return bytes == null ? null : utf8.decode(bytes);
  }

  group('NetSightReplayBodyEncoder', () {
    test('encodes maps and lists as JSON, not Dart syntax', () {
      expect(encode({'a': 1, 'b': 'x'}), '{"a":1,"b":"x"}');
      expect(encode([1, 'two']), '[1,"two"]');
    });

    test('stringifies values json cannot encode', () {
      expect(encode({'when': Duration(seconds: 1)}), '{"when":"0:00:01.000000"}');
    });

    test('encodes maps as a query string for form url encoded requests', () {
      expect(
        encode(
          {'user': 'a b', 'n': 1},
          contentType: 'application/x-www-form-urlencoded; charset=utf-8',
        ),
        'user=a+b&n=1',
      );
    });

    test('passes strings and bytes through', () {
      expect(encode('plain'), 'plain');
      expect(NetSightReplayBodyEncoder.encode([1, 2, 3]), [1, 2, 3]);
    });

    test('returns null for empty bodies', () {
      expect(encode(null), isNull);
      expect(encode(''), isNull);
      expect(encode(<int>[]), isNull);
    });

    test('isJson only holds for maps and lists that are not form encoded', () {
      expect(NetSightReplayBodyEncoder.isJson({'a': 1}, null), isTrue);
      expect(NetSightReplayBodyEncoder.isJson('{}', null), isFalse);
      expect(
        NetSightReplayBodyEncoder.isJson(
          {'a': 1},
          'application/x-www-form-urlencoded',
        ),
        isFalse,
      );
    });
  });
}
