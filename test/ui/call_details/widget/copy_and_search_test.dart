import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/ui/call_details/widget/call_request_screen.dart';
import 'package:netsight/src/ui/call_details/widget/call_response_screen.dart';

import '../../../utils/test_helper.dart';

NetSightHttpCall _call() {
  return NetSightHttpCall(3)
    ..loading = false
    ..method = 'GET'
    ..server = 'example.com'
    ..uri = 'https://example.com/api'
    ..endpoint = '/api'
    ..request = (NetSightHttpRequest()
      ..time = DateTime.now()
      ..size = 10
      ..headers = {'x-secret': 'header-secret'}
      ..body = 'secret one secret two')
    ..response = (NetSightHttpResponse()
      ..time = DateTime.now()
      ..status = 200
      ..size = 10
      ..headers = {'content-type': 'text/plain'}
      ..body = 'response secret body');
}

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

  testWidgets('section copy icon writes text and shows a SnackBar', (
    tester,
  ) async {
    final controller = NetSightVisibilityController(
      const NetSightVisibilityConfig(),
    );

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: _call(), visibility: controller),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('copy-request-headers')));
    await tester.pump();

    expect(clipboardText, 'x-secret: header-secret');
    expect(find.text('Copied Headers:'), findsOneWidget);
  });

  testWidgets('response body copy uses visibility-aware text', (tester) async {
    final controller = NetSightVisibilityController(
      const NetSightVisibilityConfig(),
    );

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallResponseScreen(call: _call(), visibility: controller),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('copy-response-body')));
    await tester.pump();

    expect(clipboardText, 'response secret body');
  });

  testWidgets('hidden sections have no copy icon', (tester) async {
    final controller = NetSightVisibilityController(
      const NetSightVisibilityConfig(hideRequestHeaders: true),
    );

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: _call(), visibility: controller),
      ),
    );

    expect(find.byKey(const ValueKey('copy-request-headers')), findsNothing);
    expect(find.text('Hidden'), findsOneWidget);
  });

  testWidgets('body search shows the case-insensitive match count', (
    tester,
  ) async {
    final controller = NetSightVisibilityController(
      const NetSightVisibilityConfig(),
    );

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(call: _call(), visibility: controller),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('search-request-body')));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'SECRET');
    await tester.pump();

    final count = find.byKey(const ValueKey('request-body-search-count'));
    expect(count, findsOneWidget);
    expect(tester.widget<Text>(count).data, '1 / 2');

    await tester.tap(find.byTooltip('Next match'));
    await tester.pump();

    expect(tester.widget<Text>(count).data, '2 / 2');
  });
}
