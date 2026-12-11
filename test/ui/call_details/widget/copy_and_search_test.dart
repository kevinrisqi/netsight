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
      ..headers = {'x-secret-header': 'header-value'}
      ..queryParameters = {'token': 'query-secret-value'}
      ..body = '{"secret_key":"body-value"}')
    ..response = (NetSightHttpResponse()
      ..time = DateTime.now()
      ..status = 200
      ..size = 10
      ..headers = {
        'content-type': 'text/plain',
        'x-response-secret': 'response-header-value',
      }
      ..body = 'response body text');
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

  Future<String> searchCount(
    WidgetTester tester,
    String query, {
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
    bool response = false,
  }) async {
    final controller = NetSightVisibilityController(visibility);
    final call = _call();
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        response
            ? CallResponseScreen(
                call: call,
                visibility: controller,
                initialDetailsView: NetSightDetailsView.detail,
              )
            : CallRequestScreen(
                call: call,
                visibility: controller,
                initialDetailsView: NetSightDetailsView.detail,
              ),
      ),
    );

    final toggleKey = response
        ? const ValueKey('search-response-fields')
        : const ValueKey('search-request-fields');
    final countKey = response
        ? const ValueKey('response-search-count')
        : const ValueKey('request-search-count');

    await tester.tap(find.byKey(toggleKey));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, query);
    await tester.pump();

    return tester.widget<Text>(find.byKey(countKey)).data!;
  }

  testWidgets('section copy icon writes text and shows a SnackBar', (
    tester,
  ) async {
    final controller = NetSightVisibilityController(
      const NetSightVisibilityConfig(),
    );

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(
          call: _call(),
          visibility: controller,
          initialDetailsView: NetSightDetailsView.detail,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('copy-request-headers')));
    await tester.pump();

    expect(clipboardText, 'x-secret-header: header-value');
    expect(find.text('Copied Headers:'), findsOneWidget);
  });

  testWidgets('response body copy uses visibility-aware text', (tester) async {
    final controller = NetSightVisibilityController(
      const NetSightVisibilityConfig(),
    );

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallResponseScreen(
          call: _call(),
          visibility: controller,
          initialDetailsView: NetSightDetailsView.detail,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('copy-response-body')));
    await tester.pump();

    expect(clipboardText, 'response body text');
  });

  testWidgets('hidden sections have no copy icon', (tester) async {
    final controller = NetSightVisibilityController(
      const NetSightVisibilityConfig(hideRequestHeaders: true),
    );

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(
          call: _call(),
          visibility: controller,
          initialDetailsView: NetSightDetailsView.detail,
        ),
      ),
    );

    expect(find.byKey(const ValueKey('copy-request-headers')), findsNothing);
    expect(find.text('Hidden'), findsOneWidget);
  });

  testWidgets('search matches a request header name', (tester) async {
    expect(await searchCount(tester, 'x-secret-header'), '1 / 1');
  });

  testWidgets('search matches a query parameter value', (tester) async {
    expect(await searchCount(tester, 'query-secret-value'), '1 / 1');
  });

  testWidgets('search matches a JSON body key case-insensitively', (
    tester,
  ) async {
    expect(await searchCount(tester, 'SECRET_KEY'), '1 / 1');
  });

  testWidgets('hidden sections are never searched', (tester) async {
    expect(
      await searchCount(
        tester,
        'x-secret-header',
        visibility: const NetSightVisibilityConfig(hideRequestHeaders: true),
      ),
      '0 / 0',
    );
  });

  testWidgets('search matches response fields', (tester) async {
    expect(
      await searchCount(tester, 'x-response-secret', response: true),
      '1 / 1',
    );
  });

  testWidgets('next button advances through request matches', (tester) async {
    final controller = NetSightVisibilityController(
      const NetSightVisibilityConfig(),
    );

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        CallRequestScreen(
          call: _call(),
          visibility: controller,
          initialDetailsView: NetSightDetailsView.detail,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('search-request-fields')));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'secret');
    await tester.pump();

    final count = find.byKey(const ValueKey('request-search-count'));
    expect(tester.widget<Text>(count).data, '1 / 3');

    await tester.tap(find.byTooltip('Next match'));
    await tester.pump();

    expect(tester.widget<Text>(count).data, '2 / 3');
  });
}
