import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/ui/call_details/widget/call_details_fab.dart';

import '../../../utils/test_helper.dart';

class _MockCore extends Mock implements NetSightCore {}

class _FakeContext extends Fake implements BuildContext {}

void main() {
  late _MockCore core;
  late NetSightHttpCall call;

  setUpAll(() {
    registerFallbackValue(_FakeContext());
    registerFallbackValue(NetSightHttpCall(0));
  });

  setUp(() {
    core = _MockCore();
    call = NetSightHttpCall(1)..loading = false;
    when(() => core.configuration).thenReturn(NetSightConfiguration());
  });

  Future<void> expand(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pump();
  }

  testWidgets('FABs have translated tooltips and no default hero tag', (
    tester,
  ) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(CallDetailsFab(call: call, core: core)),
    );
    await expand(tester);

    final fabs = tester
        .widgetList<FloatingActionButton>(find.byType(FloatingActionButton))
        .toList();
    expect(fabs, hasLength(4));
    expect(fabs.map((fab) => fab.heroTag), everyElement(isNull));
    expect(
      fabs.map((fab) => fab.tooltip),
      containsAll([
        'Replay call',
        'Share cURL command',
        'Share call',
        'Close actions',
      ]),
    );
  });

  testWidgets('menu FAB tooltip reflects the expanded state', (tester) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(CallDetailsFab(call: call, core: core)),
    );
    expect(find.byTooltip('Actions'), findsOneWidget);
    await expand(tester);
    expect(find.byTooltip('Close actions'), findsOneWidget);
  });

  testWidgets('two instances can be expanded together (no shared keys)', (
    tester,
  ) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        Column(
          children: [
            Expanded(
              child: CallDetailsFab(call: call, core: core),
            ),
            Expanded(
              child: CallDetailsFab(call: call, core: core),
            ),
          ],
        ),
      ),
    );
    for (final menu in find.byIcon(Icons.menu).evaluate().toList()) {
      await tester.tap(find.byWidget(menu.widget).first);
      await tester.pump();
    }
    expect(find.byIcon(Icons.replay), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('pushing a route with FABs does not trip hero assertions', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: Scaffold(
          floatingActionButton: CallDetailsFab(call: call, core: core),
        ),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          floatingActionButton: CallDetailsFab(call: call, core: core),
        ),
      ),
    );
    await tester.pumpAndSettle();
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('finishing replay after the page is gone does not setState', (
    tester,
  ) async {
    final completer = Completer<void>();
    when(
      () => core.replayCall(
        originalCall: any(named: 'originalCall'),
        context: any(named: 'context'),
      ),
    ).thenAnswer((_) => completer.future);

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(CallDetailsFab(call: call, core: core)),
    );
    await expand(tester);
    await tester.tap(find.byIcon(Icons.replay));
    await tester.pump();

    // The page goes away while the replay is still in flight.
    await tester.pumpWidget(TestHelper.wrapWithMaterialApp(const SizedBox()));
    completer.complete();
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('menu collapses after a replay completes while mounted', (
    tester,
  ) async {
    when(
      () => core.replayCall(
        originalCall: any(named: 'originalCall'),
        context: any(named: 'context'),
      ),
    ).thenAnswer((_) async {});

    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(CallDetailsFab(call: call, core: core)),
    );
    await expand(tester);
    await tester.tap(find.byIcon(Icons.replay));
    await tester.pump();
    expect(find.byIcon(Icons.replay), findsNothing);
  });
}
