import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/src/utils/netsight_json_prettier.dart';

void main() {
  group('NetSightJsonPrettier lossless String path', () {
    test('keeps big ints, exponents, trailing zeros and duplicate keys', () {
      const input =
          '{"big":12345678901234567890,"exp":1e2,"d":0.10,"a":1,"a":2,"neg":-0.0E+5}';
      expect(
        NetSightJsonPrettier.prettyBody(input),
        '{\n'
        '  "big": 12345678901234567890,\n'
        '  "exp": 1e2,\n'
        '  "d": 0.10,\n'
        '  "a": 1,\n'
        '  "a": 2,\n'
        '  "neg": -0.0E+5\n'
        '}',
      );
    });

    test('keeps string escapes and structural characters in strings', () {
      const input = r'{"s":"a\"b, {c}: [d]\\","u":"\u00e9\n"}';
      final out = NetSightJsonPrettier.prettyBody(input);
      expect(out, '{\n  "s": "a\\"b, {c}: [d]\\\\",\n  "u": "\\u00e9\\n"\n}');
      expect(json.decode(out), json.decode(input));
    });

    test('keeps empty containers compact', () {
      expect(
        NetSightJsonPrettier.prettyBody('{"a":{},"b":[ ],"c":[{}]}'),
        '{\n  "a": {},\n  "b": [],\n  "c": [\n    {}\n  ]\n}',
      );
      expect(NetSightJsonPrettier.prettyBody('[]'), '[]');
      expect(NetSightJsonPrettier.prettyBody(' { } '), '{}');
    });

    test('matches JsonEncoder.withIndent for ordinary JSON', () {
      final value = {
        'name': 'John',
        'tags': ['a', 'b', 1, 2.5, true, null],
        'nested': {
          'list': [
            {'x': 1},
            [],
            {},
          ],
          'empty': '',
        },
      };
      final expected = const JsonEncoder.withIndent('  ').convert(value);
      expect(NetSightJsonPrettier.prettyBody(jsonEncode(value)), expected);
      expect(NetSightJsonPrettier.prettyBody(value), expected);
    });

    test('re-indents already pretty or whitespace-heavy input', () {
      expect(
        NetSightJsonPrettier.prettyBody('{\n\t"a" :\r\n 1 ,\n "b":[1 , 2]}'),
        '{\n  "a": 1,\n  "b": [\n    1,\n    2\n  ]\n}',
      );
    });

    test('returns invalid JSON and plain text unchanged', () {
      expect(NetSightJsonPrettier.prettyBody('{"a":'), '{"a":');
      expect(NetSightJsonPrettier.prettyBody('hello'), 'hello');
      expect(NetSightJsonPrettier.prettyBody(''), '');
    });
  });

  group('NetSightJsonPrettier binary bodies', () {
    test('shows a placeholder instead of an int array', () {
      final bytes = Uint8List(1000000);
      expect(
        NetSightJsonPrettier.prettyBody(bytes),
        '<binary data, 1000000 bytes>',
      );
      expect(
        NetSightJsonPrettier.prettyBody(<int>[1, 2, 3]),
        '<binary data, 3 bytes>',
      );
      expect(NetSightJsonPrettier.isJsonBody(bytes), isFalse);
    });

    test('decoded JSON lists of ints are still JSON', () {
      expect(
        NetSightJsonPrettier.prettyBody(<dynamic>[1, 2]),
        '[\n  1,\n  2\n]',
      );
      expect(NetSightJsonPrettier.isJsonBody(<dynamic>[1, 2]), isTrue);
    });
  });
}
