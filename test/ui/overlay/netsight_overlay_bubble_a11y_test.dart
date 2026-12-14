import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/ui/overlay/netsight_overlay_bubble.dart';

void main() {
  late NetSightMemoryStorage storage;
  var taps = 0;

  setUp(() {
    NetSightOverlayBubble.resetRememberedPosition();
    storage = NetSightMemoryStorage(maxCallsCount: 10);
    taps = 0;
  });

  tearDown(NetSightOverlayBubble.resetRememberedPosition);

  Widget bubble() => MaterialApp(
    home: Scaffold(
      body: Stack(
        children: [
          NetSightOverlayBubble(
            callsStream: storage.callsStream,
            storage: storage,
            showWhenEmpty: true,
            onTap: () => taps++,
            onDismiss: () {},
          ),
        ],
      ),
    ),
  );

  const hitAreaKey = ValueKey('netsight-overlay-hit-area');

  testWidgets('tap target is at least 48x48 and extends past the pill', (
    tester,
  ) async {
    await tester.pumpWidget(bubble());
    await tester.pump();

    final size = tester.getSize(find.byKey(hitAreaKey));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));

    final pill = tester.getRect(find.byType(InkWell));
    final area = tester.getRect(find.byKey(hitAreaKey));
    expect(area.height, greaterThan(pill.height));

    // Tapping the pill itself fires once.
    await tester.tapAt(pill.center);
    await tester.pump();
    expect(taps, 1);

    // Tapping the invisible margin above the pill also fires once.
    await tester.tapAt(Offset(area.center.dx, area.top + 1));
    await tester.pump();
    expect(taps, 2);
  });

  testWidgets('exposes a labelled button to accessibility services', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(bubble());
    await tester.pump();

    final node = tester.getSemantics(find.byKey(hitAreaKey));
    final data = node.getSemanticsData();
    expect(node.label, 'Open NetSight inspector');
    expect(node.value, '0');
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    handle.dispose();
  });

  testWidgets('remembers its dragged position after being rebuilt', (
    tester,
  ) async {
    await tester.pumpWidget(bubble());
    await tester.pump();
    final initial = tester.getTopLeft(find.byType(InkWell));

    await tester.drag(find.byType(InkWell), const Offset(-80, 120));
    await tester.pump();
    final dragged = tester.getTopLeft(find.byType(InkWell));
    expect(dragged, isNot(initial));

    // The inspector opening/closing tears the bubble down and builds it again.
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pumpWidget(bubble());
    await tester.pump();

    expect(tester.getTopLeft(find.byType(InkWell)), dragged);
  });
}
