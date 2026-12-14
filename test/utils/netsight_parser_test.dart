import 'dart:typed_data';

import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/utils/netsight_json_prettier.dart';
import 'package:netsight/src/utils/netsight_parser.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../mock/build_context_mock.dart';

void main() {
  late BuildContext context;
  setUp(() {
    registerFallbackValue(TranslationKey.accept);
    context = BuildContextMock();
  });

  group("NetSightBodyParser", () {
    test("should parse json body and pretty print it", () {
      expect(
        NetSightParser.formatBody(
          context: context,
          body: '{"id":1,"name":"test"}',
          contentType: "application/json",
        ),
        '{\n  "id": 1,\n  "name": "test"\n}',
      );
    });

    test("should tryDecodeJson correctly", () {
      expect(NetSightParser.tryDecodeJson(null), isNull);
      expect(NetSightParser.tryDecodeJson(''), isNull);
      expect(NetSightParser.tryDecodeJson('{"a":1}'), {'a': 1});
      expect(NetSightParser.tryDecodeJson({'a': 1}), {'a': 1});
      expect(NetSightParser.tryDecodeJson('invalid json'), isNull);
    });

    test("should parse unknown body", () {
      expect(NetSightParser.formatBody(context: context, body: 'test'), 'test');
    });

    test("should pretty print json without application/json content type", () {
      expect(
        NetSightParser.formatBody(
          context: context,
          body: '{"id":1,"name":"test"}',
          contentType: "text/plain",
        ),
        '{\n  "id": 1,\n  "name": "test"\n}',
      );
      expect(
        NetSightParser.formatBody(
          context: context,
          body: '{\n"id":1,"name":"test"\n}',
          contentType: "application/json",
        ),
        '{\n  "id": 1,\n  "name": "test"\n}',
      );
      expect(NetSightJsonPrettier.prettyBody({'a': 1}), '{\n  "a": 1\n}');
      expect(
        NetSightJsonPrettier.prettyBody('{"a":1} trailing'),
        '{"a":1} trailing',
      );
    });

    test("should parse empty body", () {
      expect(
        NetSightParser.formatBody(context: context, body: ''),
        TranslationKey.callRequestBodyEmpty.toString(),
      );
    });

    test("should parse application/json content type", () {
      expect(
        NetSightParser.getContentType(
          context: context,
          headers: {'Content-Type': "application/json"},
        ),
        "application/json",
      );

      expect(
        NetSightParser.getContentType(
          context: context,
          headers: {'content-type': "application/json"},
        ),
        "application/json",
      );
    });

    test("should find content type case-insensitively and unwrap [value]", () {
      expect(
        NetSightParser.getContentType(
          context: context,
          headers: {'CONTENT-TYPE': "text/xml"},
        ),
        "text/xml",
      );
      expect(
        NetSightParser.getContentType(
          context: context,
          headers: {'content-type': "[application/json]"},
        ),
        "application/json",
      );
    });

    test("should not treat binary bodies as JSON", () {
      expect(NetSightParser.tryDecodeJson(Uint8List.fromList([1, 2])), isNull);
      expect(NetSightParser.isJsonBody(<int>[1, 2, 3]), isFalse);
      expect(
        NetSightParser.formatBody(context: context, body: Uint8List(5)),
        '<binary data, 5 bytes>',
      );
    });

    test("should parse unknown content type", () {
      expect(
        NetSightParser.getContentType(context: context, headers: {}),
        TranslationKey.unknown.toString(),
      );
    });

    test("should parse headers", () {
      expect(NetSightParser.parseHeaders(headers: {"id": 0}), {"id": "0"});
      expect(NetSightParser.parseHeaders(headers: {"id": "0"}), {"id": "0"});
    });

    test("should not parse headers", () {
      expect(
        () => NetSightParser.parseHeaders(headers: "test"),
        throwsArgumentError,
      );
    });
  });
}
