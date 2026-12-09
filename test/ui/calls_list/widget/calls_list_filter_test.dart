import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/model/netsight_configuration.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/ui/calls_list/page/calls_list_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../utils/test_helper.dart';

NetSightHttpCall _completedCall(int id, String endpoint, int status) =>
    NetSightHttpCall(id)
      ..loading = false
      ..method = 'GET'
      ..endpoint = endpoint
      ..response = (NetSightHttpResponse()..status = status);

Future<void> _applyStatusFilter(WidgetTester tester, String statusKey) async {
  await tester.tap(find.byTooltip('Filter'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(statusKey)));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Apply'));
  await tester.pumpAndSettle();
}

void main() {
  late NetSightCore core;

  setUp(() {
    core = NetSightCore(
      configuration: NetSightConfiguration(showInspectorOnShake: false),
    );
    final storage = core.configuration.netsightStorage;
    storage.addCall(_completedCall(1, '/success', 200));
    storage.addCall(_completedCall(2, '/failure', 500));
  });

  tearDown(() => core.dispose());

  Future<void> pumpPage(WidgetTester tester) => tester.pumpWidget(
    TestHelper.wrapWithMaterialApp(CallsListPage(core: core)),
  );

  testWidgets('applying a status filter hides non-matching calls', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.pumpAndSettle();

    expect(find.text('/success'), findsOneWidget);
    expect(find.text('/failure'), findsOneWidget);

    await _applyStatusFilter(tester, 'filter-status-success');

    expect(find.text('/success'), findsOneWidget);
    expect(find.text('/failure'), findsNothing);
    expect(find.text('2xx'), findsWidgets);

    await tester.tap(find.byTooltip('Clear filters'));
    await tester.pumpAndSettle();

    expect(find.text('/success'), findsOneWidget);
    expect(find.text('/failure'), findsOneWidget);
  });

  testWidgets('shows empty state when filters match nothing', (tester) async {
    await pumpPage(tester);
    await tester.pumpAndSettle();

    await _applyStatusFilter(tester, 'filter-status-clientError');

    expect(find.text('/success'), findsNothing);
    expect(find.text('/failure'), findsNothing);
    expect(find.text('No calls match the selected filters'), findsOneWidget);
  });
}
