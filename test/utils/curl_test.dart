import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/utils/curl.dart';

NetSightHttpCall _call(dynamic body) {
  return NetSightHttpCall(1)
    ..method = 'POST'
    ..server = 'example.com'
    ..endpoint = '/api/items'
    ..secure = true
    ..request = (NetSightHttpRequest()..body = body);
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
        contains(r'''--data $'{"name":"John","tags":["a","b"],"age":30}' '''),
      );
      expect(cmd, isNot(contains('{name:')));
    });

    test('encodes an already-decoded List body as JSON', () {
      final cmd = Curl.getCurlCommand(
        _call([
          {'id': 1},
        ]),
      );

      expect(cmd, contains(r'''--data $'[{"id":1}]' '''));
    });

    test('keeps String bodies and escapes quotes, backslashes, newlines', () {
      final cmd = Curl.getCurlCommand(_call('{"msg":"it\'s \\"ok\\""}\nend'));

      expect(cmd, contains(r'''--data $'{"msg":"it\'s \\"ok\\""}\nend' '''));
    });

    test('omits --data when there is no body', () {
      expect(Curl.getCurlCommand(_call(null)), isNot(contains('--data')));
      expect(Curl.getCurlCommand(_call('')), isNot(contains('--data')));
    });
  });
}
