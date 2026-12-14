import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/ui/call_details/page/call_details_page.dart';
import 'package:netsight/src/ui/call_details/widget/call_request_screen.dart';
import 'package:netsight/src/ui/call_details/widget/call_response_screen.dart';
import 'package:netsight/src/utils/netsight_copy_utils.dart';

import '../../../utils/test_helper.dart';

NetSightHttpCall _jsonCall() {
  return NetSightHttpCall(42)
    ..loading = false
    ..method = 'POST'
    ..server = 'example.com'
    ..secure = true
    ..uri = 'https://example.com/api/v1/auth/login'
    ..endpoint = '/api/v1/auth/login'
    ..duration = 320
    ..request = (NetSightHttpRequest()
      ..time = DateTime.now()
      ..size = 40
      ..headers = {'content-type': 'application/json'}
      ..body = '{"email":"qa@garapin.id","password":"secret","remember":true}')
    ..response = (NetSightHttpResponse()
      ..time = DateTime.now()
      ..status = 200
      ..size = 1200
      ..headers = {'content-type': 'application/json'}
      ..body = '{"token":"eyJhbGciOi","user":{"id":7,"name":"QA"}}');
}

NetSightVisibilityController _visibility([
  NetSightVisibilityConfig config = const NetSightVisibilityConfig(),
]) => NetSightVisibilityController(config);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String? clipboardText;

  setUp(() {
    clipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('request Simple is the default and shows pretty JSON', (
    tester,
  ) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: _jsonCall(), visibility: _visibility()),
      ),
    );
    await tester.pump();

    expect(find.text('Simple'), findsOneWidget);
    expect(find.text('Detail'), findsOneWidget);
    expect(find.textContaining('"email": "qa@garapin.id"'), findsOneWidget);
    expect(find.textContaining('"remember": true'), findsOneWidget);
    // Detail-only section headers are not shown in Simple.
    expect(find.text('Headers:'), findsNothing);
  });

  testWidgets('Simple JSON body is syntax-highlighted in Racoon colors', (
    tester,
  ) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: _jsonCall(), visibility: _visibility()),
      ),
    );
    await tester.pump();

    final bodyFinder = find.textContaining('"email": "qa@garapin.id"');
    expect(bodyFinder, findsOneWidget);

    // SelectableText.rich renders through a read-only EditableText; the
    // colored spans are held by its controller's TextSpan.
    final editable = tester.widget<EditableText>(bodyFinder);
    final span = editable.controller.buildTextSpan(
      context: tester.element(bodyFinder),
      withComposing: false,
    );

    final colors = <Color?>{};
    void walk(InlineSpan span) {
      if (span is TextSpan) {
        colors.add(span.style?.color);
        span.children?.forEach(walk);
      }
    }

    walk(span);

    // Racoon palette: purple bold keys, green string values, orange bools.
    expect(colors, contains(Colors.purple[700]));
    expect(colors, contains(Colors.green[700]));
    expect(colors, contains(Colors.orange[700]));
  });

  testWidgets('response Simple is the default and shows pretty JSON', (
    tester,
  ) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallResponseScreen(call: _jsonCall(), visibility: _visibility()),
      ),
    );
    await tester.pump();

    expect(find.textContaining('"token": "eyJhbGciOi"'), findsOneWidget);
    expect(find.textContaining('"name": "QA"'), findsOneWidget);
    expect(find.textContaining('200'), findsOneWidget);
  });

  testWidgets('simple request copy puts the exact pretty JSON on clipboard', (
    tester,
  ) async {
    final call = _jsonCall();
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: call, visibility: _visibility()),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('copy-simple-request')));
    await tester.pump();

    expect(clipboardText, NetSightCopyUtils.simpleRequestText(call));
    expect(
      clipboardText,
      '{\n  "email": "qa@garapin.id",\n'
      '  "password": "secret",\n'
      '  "remember": true\n}',
    );
    expect(find.textContaining('Copied'), findsOneWidget);
  });

  testWidgets('simple response copy puts the exact pretty JSON on clipboard', (
    tester,
  ) async {
    final call = _jsonCall();
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallResponseScreen(call: call, visibility: _visibility()),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('copy-simple-response')));
    await tester.pump();

    expect(
      clipboardText,
      '{\n  "token": "eyJhbGciOi",\n'
      '  "user": {\n'
      '    "id": 7,\n'
      '    "name": "QA"\n'
      '  }\n}',
    );
  });

  testWidgets('GET request without body shows query parameters as JSON', (
    tester,
  ) async {
    final call = NetSightHttpCall(43)
      ..loading = false
      ..method = 'GET'
      ..endpoint = '/api/items'
      ..request = (NetSightHttpRequest()
        ..body = ''
        ..queryParameters = {'page': 2, 'q': 'dart'});

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: call, visibility: _visibility()),
      ),
    );
    await tester.pump();

    expect(find.textContaining('"page": 2'), findsOneWidget);
    expect(find.textContaining('"q": "dart"'), findsOneWidget);
    expect(find.text('No body'), findsNothing);
  });

  testWidgets('request without body or query shows muted No body line', (
    tester,
  ) async {
    final call = NetSightHttpCall(44)
      ..loading = false
      ..method = 'GET'
      ..endpoint = '/api/items'
      ..request = (NetSightHttpRequest()..body = '');

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: call, visibility: _visibility()),
      ),
    );
    await tester.pump();

    expect(find.text('No body'), findsOneWidget);
  });

  testWidgets('hidden request body shows Hidden row and disables copy', (
    tester,
  ) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(
          call: _jsonCall(),
          visibility: _visibility(
            const NetSightVisibilityConfig(
              hideRequestBody: true,
              hideRequestQueryParameters: true,
              hideRequestFormData: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Hidden'), findsOneWidget);
    final button = tester.widget<IconButton>(
      find.byKey(const ValueKey('copy-simple-request')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('switching to Detail shows full sections', (tester) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: _jsonCall(), visibility: _visibility()),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Detail'));
    await tester.pump();

    expect(find.text('Headers:'), findsOneWidget);
    expect(find.textContaining('"email": "qa@garapin.id"'), findsNothing);
  });

  testWidgets('view choice persists when switching between tabs', (
    tester,
  ) async {
    final core = NetSightCore(configuration: NetSightConfiguration());
    addTearDown(core.dispose);
    final call = _jsonCall();
    await core.addCall(call);

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: core.configuration.navigatorKey,
        home: CallDetailsPage(call: call, core: core),
      ),
    );
    await tester.pumpAndSettle();

    // Land on the Request tab and switch to Detail.
    await tester.tap(find.text('Request'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Detail'));
    await tester.pumpAndSettle();
    expect(find.text('Headers:'), findsOneWidget);

    // The Response tab shares the choice: it opens in Detail too.
    await tester.tap(find.text('Response'));
    await tester.pumpAndSettle();
    expect(find.text('Received:'), findsOneWidget);
    expect(core.detailsView.value, NetSightDetailsView.detail);

    // Back to the Request tab: still Detail.
    await tester.tap(find.text('Request'));
    await tester.pumpAndSettle();
    expect(find.text('Headers:'), findsOneWidget);
  });

  testWidgets('config detailsView detail opens in Detail', (tester) async {
    final core = NetSightCore(
      configuration: NetSightConfiguration(
        detailsView: NetSightDetailsView.detail,
      ),
    );
    addTearDown(core.dispose);
    final call = _jsonCall();
    await core.addCall(call);

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: core.configuration.navigatorKey,
        home: CallDetailsPage(call: call, core: core),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Request'));
    await tester.pumpAndSettle();

    // Detail sections are visible immediately, pretty Simple JSON is not.
    expect(find.text('Headers:'), findsOneWidget);
    expect(find.textContaining('"email": "qa@garapin.id"'), findsNothing);
  });

  testWidgets('simple search highlights matches in the JSON text', (
    tester,
  ) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: _jsonCall(), visibility: _visibility()),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('search-request-fields')));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'email');
    await tester.pump();

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('request-search-count')))
          .data,
      '1 / 1',
    );
  });

  testWidgets('typing a search query does not re-run pretty-printing', (
    tester,
  ) async {
    final call = _jsonCall();
    NetSightCopyUtils.debugPrettyPrintCounter = 0;
    addTearDown(() => NetSightCopyUtils.debugPrettyPrintCounter = null);

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: call, visibility: _visibility()),
      ),
    );
    await tester.pump();
    expect(find.textContaining('"email": "qa@garapin.id"'), findsOneWidget);
    final afterFirstBuild = NetSightCopyUtils.debugPrettyPrintCounter;
    expect(afterFirstBuild, greaterThan(0));

    await tester.tap(find.byKey(const ValueKey('search-request-fields')));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'e');
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'em');
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'email');
    await tester.pump();

    // Memoized: keystrokes rebuild the search bar only, not the body text.
    expect(NetSightCopyUtils.debugPrettyPrintCounter, afterFirstBuild);
  });

  testWidgets('large JSON body is formatted off-thread and copied in full', (
    tester,
  ) async {
    final items = [
      for (var i = 0; i < 6000; i++) {'id': i, 'name': 'item-$i'},
    ];
    final rawBody = jsonEncode({'items': items});
    expect(rawBody.length, greaterThan(kNetSightSimpleAsyncThreshold));

    final call = NetSightHttpCall(77)
      ..loading = false
      ..method = 'POST'
      ..endpoint = '/api/v1/items'
      ..request = (NetSightHttpRequest()
        ..headers = {'content-type': 'application/json'}
        ..body = rawBody)
      ..response = (NetSightHttpResponse()
        ..status = 200
        ..headers = {'content-type': 'application/json'}
        ..body = rawBody);

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: call, visibility: _visibility()),
      ),
    );

    // While the isolate formats, the parsing indicator shows and copy is
    // disabled.
    await tester.pump();
    expect(find.text('Parsing JSON...'), findsOneWidget);
    final copyButton = tester.widget<IconButton>(
      find.byKey(const ValueKey('copy-simple-request')),
    );
    expect(copyButton.onPressed, isNull);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final expectedPretty = prettyPrintSimpleText(rawBody);
    expect(find.textContaining('"name": "item-0"'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('copy-simple-request')));
    await tester.pump();
    expect(clipboardText, expectedPretty);
  });

  testWidgets('large response body is formatted off-thread and copied fully', (
    tester,
  ) async {
    final items = [
      for (var i = 0; i < 6000; i++) {'id': i, 'name': 'item-$i'},
    ];
    final rawBody = jsonEncode({'items': items});

    final call = NetSightHttpCall(78)
      ..loading = false
      ..method = 'GET'
      ..endpoint = '/api/v1/items'
      ..duration = 120
      ..request = (NetSightHttpRequest()..body = '')
      ..response = (NetSightHttpResponse()
        ..status = 200
        ..size = rawBody.length
        ..headers = {'content-type': 'application/json'}
        ..body = rawBody);

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallResponseScreen(call: call, visibility: _visibility()),
      ),
    );
    await tester.pump();
    expect(find.text('Parsing JSON...'), findsOneWidget);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('"name": "item-0"'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('copy-simple-response')));
    await tester.pump();
    expect(clipboardText, prettyPrintSimpleText(rawBody));
  });
}
