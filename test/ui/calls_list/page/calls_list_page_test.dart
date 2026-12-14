import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/model/netsight_configuration.dart';
import 'package:netsight/src/ui/calls_list/page/calls_list_page.dart';

import '../../../utils/test_helper.dart';

void main() {
  late NetSightCore core;

  setUp(() {
    core = NetSightCore(
      configuration: NetSightConfiguration(showInspectorOnShake: false),
    );
  });

  tearDown(() => core.dispose());

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(CallsListPage(core: core)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('app bar buttons have translated tooltips', (tester) async {
    await pumpPage(tester);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.byTooltip('Filter'), findsOneWidget);
  });

  testWidgets('logger tab shows its actions and FABs without hero tags', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.text('Logger'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Toggle raw Android logs'), findsOneWidget);
    expect(find.byTooltip('Clear logs'), findsWidgets);
    expect(find.byTooltip('Scroll to top'), findsOneWidget);
    expect(find.byTooltip('Scroll to bottom'), findsOneWidget);

    final fabs = tester.widgetList<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fabs.map((fab) => fab.heroTag), everyElement(isNull));

    // Back on the inspector tab the logger actions are gone again.
    await tester.tap(find.text('Inspector'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Toggle raw Android logs'), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('switching tabs repeatedly does not throw', (tester) async {
    await pumpPage(tester);
    for (final tab in ['Timeline', 'Logger', 'Inspector', 'Timeline']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('disposing the page right after building is safe', (
    tester,
  ) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(CallsListPage(core: core)),
    );
    await tester.pumpWidget(TestHelper.wrapWithMaterialApp(const SizedBox()));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
