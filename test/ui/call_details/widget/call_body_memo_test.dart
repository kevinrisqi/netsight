import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/ui/call_details/widget/call_request_screen.dart';
import 'package:netsight/src/ui/call_details/widget/call_response_screen.dart';
import 'package:netsight/src/ui/call_details/widget/call_simple_body.dart';
import 'package:netsight/src/ui/call_details/widget/simple_body_formatter.dart';
import 'package:netsight/src/ui/common/json_viewer.dart';
import 'package:netsight/src/utils/netsight_copy_utils.dart';

import '../../../utils/test_helper.dart';

NetSightHttpCall _requestCall({
  dynamic body = '',
  Map<String, dynamic>? query,
  List<NetSightFormDataField>? fields,
}) {
  return NetSightHttpCall(1)
    ..loading = false
    ..method = 'POST'
    ..endpoint = '/api'
    ..request = (NetSightHttpRequest()
      ..headers = {'content-type': 'text/plain'}
      ..body = body
      ..queryParameters = query ?? <String, dynamic>{}
      ..formDataFields = fields);
}

NetSightHttpCall _responseCall({
  required dynamic body,
  Map<String, String>? headers,
  String uri = '',
}) {
  return NetSightHttpCall(2)
    ..loading = false
    ..method = 'GET'
    ..endpoint = '/res'
    ..uri = uri
    ..request = (NetSightHttpRequest()..body = '')
    ..response = (NetSightHttpResponse()
      ..status = 200
      ..headers = headers ?? <String, String>{}
      ..body = body);
}

Future<void> _settleIsolate(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  tearDown(() {
    NetSightCopyUtils.debugPrettyPrintCounter = null;
  });

  group('request memoization', () {
    testWidgets('query parameters are hashed by content, so rebuilds hit', (
      tester,
    ) async {
      final call = _requestCall(
        body: '',
        query: {
          'page': 1,
          'q': 'dart',
          'tags': ['a', 'b'],
        },
      );
      NetSightCopyUtils.debugPrettyPrintCounter = 0;

      Widget build() =>
          TestHelper.wrapWithMaterialApp(CallRequestScreen(call: call));

      await tester.pumpWidget(build());
      await tester.pump();
      expect(find.textContaining('"q": "dart"'), findsOneWidget);
      final afterFirst = NetSightCopyUtils.debugPrettyPrintCounter;
      expect(afterFirst, greaterThan(0));

      for (var i = 0; i < 3; i++) {
        await tester.pumpWidget(build());
        await tester.pump();
      }
      expect(NetSightCopyUtils.debugPrettyPrintCounter, afterFirst);
    });

    testWidgets('form data is hashed by content, so rebuilds hit', (
      tester,
    ) async {
      final call = _requestCall(
        fields: [
          const NetSightFormDataField('name', 'Alice'),
          const NetSightFormDataField('city', 'Jakarta'),
        ],
      );
      NetSightCopyUtils.debugPrettyPrintCounter = 0;
      Widget build() =>
          TestHelper.wrapWithMaterialApp(CallRequestScreen(call: call));

      await tester.pumpWidget(build());
      await tester.pump();
      final afterFirst = NetSightCopyUtils.debugPrettyPrintCounter;

      // Replace the list with an equal-content copy: still a hit.
      call.request!.formDataFields = [
        const NetSightFormDataField('name', 'Alice'),
        const NetSightFormDataField('city', 'Jakarta'),
      ];
      await tester.pumpWidget(build());
      await tester.pump();
      expect(NetSightCopyUtils.debugPrettyPrintCounter, afterFirst);

      // Changed content recomputes.
      call.request!.formDataFields = [
        const NetSightFormDataField('name', 'Bob'),
      ];
      await tester.pumpWidget(build());
      await tester.pump();
      expect(find.textContaining('name: Bob'), findsOneWidget);
    });

    testWidgets('parent rebuilds do not restart in-flight large formatting', (
      tester,
    ) async {
      final items = [
        for (var i = 0; i < 6000; i++) {'id': i, 'name': 'item-$i'},
      ];
      final rawBody = jsonEncode({'items': items});
      final call = _requestCall(body: rawBody);
      FormattedBodyMemo.debugComputeCount = 0;

      Widget build() =>
          TestHelper.wrapWithMaterialApp(CallRequestScreen(call: call));

      await tester.pumpWidget(build());
      await tester.pump();
      expect(find.text('Parsing JSON...'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await tester.pumpWidget(build());
        await tester.pump();
        expect(find.text('Parsing JSON...'), findsOneWidget);
      }
      expect(FormattedBodyMemo.debugComputeCount, 1);

      await _settleIsolate(tester);
      expect(find.textContaining('"name": "item-0"'), findsOneWidget);
      expect(FormattedBodyMemo.debugComputeCount, 1);
    });

    testWidgets('large body kind is classified off the UI thread', (
      tester,
    ) async {
      final raw = jsonEncode({
        'items': [for (var i = 0; i < 6000; i++) 'item-$i'],
      });
      final result = formatSimpleBody(raw);
      expect(result.$2, NetSightSimpleBodyKind.json);
      expect(formatSimpleBody('plain words').$2, NetSightSimpleBodyKind.text);
      expect(formatSimpleBody('').$2, NetSightSimpleBodyKind.none);
    });
  });

  group('request Simple view for non-JSON text', () {
    testWidgets('form post shows form data instead of "Body is empty"', (
      tester,
    ) async {
      final call = _requestCall(
        fields: [const NetSightFormDataField('name', 'Alice')],
      );
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(CallRequestScreen(call: call)),
      );
      await tester.pump();

      expect(find.textContaining('name: Alice'), findsOneWidget);
      expect(find.text('Body is empty'), findsNothing);
    });

    testWidgets('plain text body is searchable and highlighted', (
      tester,
    ) async {
      final call = _requestCall(body: 'hello brave new world');
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(CallRequestScreen(call: call)),
      );
      await tester.pump();
      expect(find.textContaining('hello brave new world'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('search-request-fields')));
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'brave');
      await tester.pump();

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('request-search-count')))
            .data,
        '1 / 1',
      );
    });

    testWidgets('copy tooltip says "Copy body" for non-JSON text', (
      tester,
    ) async {
      final call = _requestCall(body: 'just text');
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(CallRequestScreen(call: call)),
      );
      await tester.pump();
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('copy-simple-request')),
            )
            .tooltip,
        'Copy body',
      );
    });

    testWidgets('copy tooltip says "Copy JSON" for JSON', (tester) async {
      final call = _requestCall(body: '{"a":1}');
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(CallRequestScreen(call: call)),
      );
      await tester.pump();
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('copy-simple-request')),
            )
            .tooltip,
        'Copy JSON',
      );
    });
  });

  group('tab state is kept alive', () {
    testWidgets('search text survives switching tabs', (tester) async {
      final call = _requestCall(body: 'hello brave new world');
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          DefaultTabController(
            length: 2,
            child: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: 'one'),
                    Tab(text: 'two'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      CallRequestScreen(call: call),
                      const Center(child: Text('other tab')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('search-request-fields')));
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'brave');
      await tester.pump();

      await tester.tap(find.text('two'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('one'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextField, 'brave'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('request-search-count')))
            .data,
        '1 / 1',
      );
    });
  });

  group('response body routing without a content-type', () {
    testWidgets('JSON map renders as JSON, not unsupported content', (
      tester,
    ) async {
      final call = _responseCall(body: {'hello': 'world'});
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          CallResponseScreen(
            call: call,
            initialDetailsView: NetSightDetailsView.detail,
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(JsonViewer), findsOneWidget);
      expect(find.text('Show unsupported body'), findsNothing);
    });

    testWidgets('plain text without content-type is shown', (tester) async {
      final call = _responseCall(body: 'Just some readable text');
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          CallResponseScreen(
            call: call,
            initialDetailsView: NetSightDetailsView.detail,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Just some readable text'), findsOneWidget);
    });

    testWidgets('byte bodies stay unsupported without a content-type', (
      tester,
    ) async {
      final call = _responseCall(body: Uint8List.fromList([0, 1, 2, 3]));
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          CallResponseScreen(
            call: call,
            initialDetailsView: NetSightDetailsView.detail,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Show unsupported body'), findsOneWidget);
      expect(find.byType(JsonViewer), findsNothing);
    });

    testWidgets('binary-looking strings stay unsupported', (tester) async {
      expect(bodyLooksLikeText('abc\u0000def'), isFalse);
      expect(bodyLooksLikeText('plain text'), isTrue);
      expect(bodyLooksLikeText({'a': 1}), isTrue);
      expect(bodyLooksLikeText(<int>[1, 2, 3]), isFalse);
      expect(bodyLooksLikeText(<dynamic>[1, 2, 3]), isTrue);
      expect(bodyLooksLikeText(Uint8List(2)), isFalse);
    });

    testWidgets('Simple view shows JSON map pretty-printed without a header', (
      tester,
    ) async {
      final call = _responseCall(body: {'hello': 'world'});
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(CallResponseScreen(call: call)),
      );
      await tester.pump();
      expect(find.textContaining('"hello": "world"'), findsOneWidget);
    });
  });

  group('large Simple text', () {
    testWidgets('large non-JSON text is gated, then chunked', (tester) async {
      final text = 'x' * (kNetSightSimpleAsyncThreshold + 5000);
      final call = _responseCall(
        body: text,
        headers: {'content-type': 'text/plain'},
      );
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(CallResponseScreen(call: call)),
      );
      await tester.pump();
      await _settleIsolate(tester);

      expect(find.text('Show body'), findsOneWidget);

      await tester.tap(find.text('Show body'));
      await tester.pump();
      expect(find.text('Show body'), findsNothing);
      expect(find.textContaining('xxxxxxxx'), findsWidgets);
    });

    test('long single lines are split by characters', () {
      final chunks = chunkSimpleBodyText('a' * 35000);
      expect(chunks.length, 4);
      expect(chunks.every((c) => c.length <= kSimpleBodyChunkChars), isTrue);
      expect(chunks.join(), 'a' * 35000);
    });

    test('short lines are grouped by line count', () {
      final text = List.generate(450, (i) => 'line $i').join('\n');
      final chunks = chunkSimpleBodyText(text);
      expect(chunks.length, 3);
      expect(chunks.join('\n'), text);
      expect(chunkSimpleBodyText(''), ['']);
    });

    test('mixed long and short lines keep order', () {
      final text = ['short', 'b' * 25000, 'tail'].join('\n');
      final chunks = chunkSimpleBodyText(text);
      expect(chunks.first, 'short');
      expect(chunks.last, 'tail');
      expect(chunks.sublist(1, chunks.length - 1).join(), 'b' * 25000);
    });
  });

  group('response misc', () {
    testWidgets('pending response shows localized awaiting text', (
      tester,
    ) async {
      final call = NetSightHttpCall(9)..loading = true;
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(CallResponseScreen(call: call)),
      );
      await tester.pump();
      expect(find.text('Awaiting response...'), findsOneWidget);
    });

    testWidgets('image bytes render from memory with contain fit', (
      tester,
    ) async {
      final call = _responseCall(
        body: Uint8List.fromList(List<int>.filled(16, 1)),
        headers: {'content-type': 'image/png'},
        uri: 'https://example.com/img.png',
      );
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          CallResponseScreen(
            call: call,
            initialDetailsView: NetSightDetailsView.detail,
          ),
        ),
      );
      await tester.pump();
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<MemoryImage>());
      expect(image.fit, BoxFit.contain);
      expect(image.errorBuilder, isNotNull);
    });

    testWidgets('network image uses contain fit and an error builder', (
      tester,
    ) async {
      final call = _responseCall(
        body: '',
        headers: {'content-type': 'image/png'},
        uri: 'https://example.com/img.png',
      );
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          CallResponseScreen(
            call: call,
            initialDetailsView: NetSightDetailsView.detail,
          ),
        ),
      );
      await tester.pump();
      tester.takeException();
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<NetworkImage>());
      expect(image.fit, BoxFit.contain);
      expect(image.errorBuilder, isNotNull);
    });

    testWidgets('video button is disabled for an unparsable url', (
      tester,
    ) async {
      final call = _responseCall(
        body: '',
        headers: {'content-type': 'video/mp4'},
        uri: 'http://[invalid',
      );
      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          CallResponseScreen(
            call: call,
            initialDetailsView: NetSightDetailsView.detail,
          ),
        ),
      );
      await tester.pump();
      final button = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Open video in web browser'),
      );
      expect(button.onPressed, isNull);
    });
  });
}
