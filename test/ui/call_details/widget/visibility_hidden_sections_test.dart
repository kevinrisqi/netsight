import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/ui/call_details/widget/call_hidden_row.dart';
import 'package:netsight/src/ui/call_details/widget/call_overview_screen.dart';
import 'package:netsight/src/ui/call_details/widget/call_request_screen.dart';
import 'package:netsight/src/ui/call_details/widget/call_response_screen.dart';

import '../../../utils/test_helper.dart';

NetSightHttpCall _call() {
  return NetSightHttpCall(1)
    ..loading = false
    ..server = 'secret.example.com'
    ..client = 'Dio'
    ..tag = 'secret-tag'
    ..request = (NetSightHttpRequest()
      ..size = 42
      ..time = DateTime.now()
      ..headers = {
        'content-type': 'text/plain',
        'x-secret': 'request-header-secret',
      }
      ..body = 'request-body-secret'
      ..queryParameters = {'token': 'query-secret'}
      ..formDataFields = [NetSightFormDataField('password', 'form-secret')]
      ..cookies = [NetSightCookie('session', 'cookie-secret')])
    ..response = (NetSightHttpResponse()
      ..status = 418
      ..size = 99
      ..time = DateTime.now()
      ..headers = {'x-secret': 'response-header-secret'}
      ..body = 'response-body-secret');
}

void main() {
  group('Call details visibility', () {
    testWidgets('hidden request sections are not rendered', (tester) async {
      final call = _call();
      final controller = NetSightVisibilityController(
        const NetSightVisibilityConfig(
          hideRequestHeaders: true,
          hideRequestQueryParameters: true,
          hideRequestFormData: true,
          hideRequestBody: true,
        ),
      );

      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          CallRequestScreen(
            call: call,
            visibility: controller,
            initialDetailsView: NetSightDetailsView.detail,
          ),
        ),
      );

      expect(find.byType(CallHiddenRow), findsNWidgets(4));
      expect(find.text('Hidden'), findsNWidgets(4));
      expect(find.text('request-header-secret'), findsNothing);
      expect(find.text('text/plain'), findsNothing);
      expect(find.text('request-body-secret'), findsNothing);
      expect(find.text('query-secret'), findsNothing);
      expect(find.text('form-secret'), findsNothing);
      expect(find.text('Bytes sent:'), findsOneWidget);
    });

    testWidgets('hidden response sections are not rendered', (tester) async {
      final call = _call();
      final controller = NetSightVisibilityController(
        const NetSightVisibilityConfig(
          hideResponseHeaders: true,
          hideResponseBody: true,
          hideResponseStatus: true,
          hideResponseSize: true,
        ),
      );

      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          CallResponseScreen(
            call: call,
            visibility: controller,
            initialDetailsView: NetSightDetailsView.detail,
          ),
        ),
      );

      expect(find.byType(CallHiddenRow), findsNWidgets(4));
      expect(find.text('Hidden'), findsNWidgets(4));
      expect(find.text('response-header-secret'), findsNothing);
      expect(find.text('response-body-secret'), findsNothing);
      expect(find.text('418'), findsNothing);
      expect(find.text('Bytes received:'), findsOneWidget);
    });

    testWidgets('hidden overview sections are not rendered', (tester) async {
      final call = _call();
      final controller = NetSightVisibilityController(
        const NetSightVisibilityConfig(
          hideServer: true,
          hideClient: true,
          hideTag: true,
        ),
      );

      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          CallOverviewScreen(call: call, visibility: controller),
        ),
      );

      expect(find.byType(CallHiddenRow), findsNWidgets(3));
      expect(find.text('secret.example.com'), findsNothing);
      expect(find.text('secret-tag'), findsNothing);
      expect(find.text('Dio'), findsNothing);
    });

    testWidgets('visible sections still render their data', (tester) async {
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

      expect(find.byType(CallHiddenRow), findsNothing);
      expect(find.text('request-body-secret'), findsOneWidget);
      expect(find.text('request-header-secret'), findsOneWidget);
    });
  });
}
