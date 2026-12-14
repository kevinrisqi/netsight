import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/ui/calls_list/widget/timeline_screen.dart';

class _MockCore extends Mock implements NetSightCore {}

// ignore: must_be_immutable
class _TimedCall extends NetSightHttpCall {
  _TimedCall(super.id, this._created);

  final DateTime _created;

  @override
  DateTime get createdTime => _created;
}

NetSightHttpCall _done(
  int id,
  DateTime start,
  Duration duration, {
  int status = 200,
}) => _TimedCall(id, start)
  ..endpoint = '/call-$id'
  ..loading = false
  ..response = (NetSightHttpResponse()
    ..status = status
    ..time = start.add(duration));

NetSightHttpCall _pending(int id, DateTime start) => _TimedCall(id, start)
  ..endpoint = '/pending-$id'
  ..loading = true;

void main() {
  late _MockCore core;

  setUp(() {
    core = _MockCore();
    TimelineScreen.debugTickCount = 0;
  });

  Future<void> pump(
    WidgetTester tester,
    List<NetSightHttpCall> calls, {
    bool tickersEnabled = true,
    bool isActive = true,
  }) async {
    when(() => core.callsStream).thenAnswer((_) => Stream.value(calls));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TickerMode(
            enabled: tickersEnabled,
            child: TimelineScreen(
              netsightCore: core,
              isActive: isActive,
              onListItemPressed: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Size canvasSize(WidgetTester tester) => tester.getSize(
    find
        .descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(SizedBox),
        )
        .first,
  );

  int gridLines(WidgetTester tester) => tester
      .widgetList<Container>(find.byType(Container))
      .where((c) => c.constraints == BoxConstraints.tightFor(width: 1))
      .length;

  group('live refresh timer', () {
    testWidgets('ticks at a coarse interval while a call is pending', (
      tester,
    ) async {
      await pump(tester, [_pending(1, DateTime.now())]);
      await tester.pump(const Duration(seconds: 1));
      // 250 ms interval: about four ticks per second (was twenty at 50 ms).
      expect(TimelineScreen.debugTickCount, inInclusiveRange(3, 5));
    });

    testWidgets('is paused while ticker mode is disabled', (tester) async {
      await pump(tester, [_pending(1, DateTime.now())], tickersEnabled: false);
      await tester.pump(const Duration(seconds: 2));
      expect(TimelineScreen.debugTickCount, 0);
    });

    testWidgets('is paused while the tab is not active', (tester) async {
      await pump(tester, [_pending(1, DateTime.now())], isActive: false);
      await tester.pump(const Duration(seconds: 2));
      expect(TimelineScreen.debugTickCount, 0);
    });

    testWidgets('does not tick when nothing is pending', (tester) async {
      await pump(tester, [
        _done(1, DateTime.now(), const Duration(milliseconds: 100)),
      ]);
      await tester.pump(const Duration(seconds: 2));
      expect(TimelineScreen.debugTickCount, 0);
    });
  });

  group('canvas size limits', () {
    testWidgets('multi-hour sessions stay within the width cap', (
      tester,
    ) async {
      final start = DateTime.now().subtract(const Duration(hours: 10));
      await pump(tester, [
        _done(1, start, const Duration(minutes: 30)),
        _done(2, start.add(const Duration(hours: 9)), const Duration(hours: 1)),
      ]);

      expect(canvasSize(tester).width, lessThanOrEqualTo(20000));
      expect(gridLines(tester), lessThanOrEqualTo(150));
    });

    testWidgets('long busy spans use a bounded number of grid lines', (
      tester,
    ) async {
      final start = DateTime.now().subtract(const Duration(hours: 2));
      await pump(tester, [_done(1, start, const Duration(hours: 1))]);

      expect(gridLines(tester), inInclusiveRange(1, 150));
      expect(canvasSize(tester).width, lessThanOrEqualTo(20000));
    });

    testWidgets('long idle gaps are collapsed into a marker', (tester) async {
      final start = DateTime.now().subtract(const Duration(hours: 3));
      await pump(tester, [
        _done(1, start, const Duration(milliseconds: 300)),
        _done(
          2,
          start.add(const Duration(hours: 2)),
          const Duration(milliseconds: 300),
        ),
      ]);

      // Without compression two hours would need 3.6M px.
      expect(canvasSize(tester).width, lessThan(2000));
      expect(find.textContaining('⋯'), findsOneWidget);
      expect(find.text('/call-1 (300ms)'), findsOneWidget);
      expect(find.text('/call-2 (300ms)'), findsOneWidget);
    });

    testWidgets('close calls are not collapsed', (tester) async {
      final start = DateTime.now().subtract(const Duration(seconds: 10));
      await pump(tester, [
        _done(1, start, const Duration(milliseconds: 300)),
        _done(
          2,
          start.add(const Duration(milliseconds: 1500)),
          const Duration(milliseconds: 300),
        ),
      ]);
      expect(find.textContaining('⋯'), findsNothing);
    });

    testWidgets('bar positions keep call order on the compressed axis', (
      tester,
    ) async {
      final start = DateTime.now().subtract(const Duration(hours: 3));
      await pump(tester, [
        _done(1, start, const Duration(milliseconds: 300)),
        _done(
          2,
          start.add(const Duration(hours: 1)),
          const Duration(milliseconds: 300),
        ),
        _done(
          3,
          start.add(const Duration(hours: 2)),
          const Duration(milliseconds: 300),
        ),
      ]);
      final x1 = tester.getTopLeft(find.textContaining('/call-1')).dx;
      final x2 = tester.getTopLeft(find.textContaining('/call-2')).dx;
      final x3 = tester.getTopLeft(find.textContaining('/call-3')).dx;
      expect(x1, lessThan(x2));
      expect(x2, lessThan(x3));
    });
  });

  testWidgets('bar labels use dark text on bright pending bars', (
    tester,
  ) async {
    await pump(tester, [_pending(1, DateTime.now())]);
    final text = tester.widget<Text>(find.textContaining('/pending-1'));
    expect(text.style?.color, Colors.black87);
  });
}
