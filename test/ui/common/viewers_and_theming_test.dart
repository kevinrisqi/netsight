import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/ui/calls_list/widget/call_list_item_widget.dart';
import 'package:netsight/src/ui/common/json_viewer.dart';
import 'package:netsight/src/ui/common/netsight_copy_helper.dart';
import 'package:netsight/src/ui/common/netsight_json_highlight.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:netsight/src/ui/common/xml_viewer.dart';

Widget _app(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme,
  localizationsDelegates: const [
    DefaultMaterialLocalizations.delegate,
    DefaultWidgetsLocalizations.delegate,
  ],
  supportedLocales: const [Locale('en', 'US')],
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Future<void> _waitForIsolate(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });
  await tester.pump();
}

String _largeJson() =>
    jsonEncode({'items': List.generate(2000, (i) => 'value-$i')});

String _largeXml() =>
    '<root>${List.generate(1000, (i) => '<item>value-$i</item>').join()}</root>';

void main() {
  group('JsonViewer', () {
    testWidgets('invalid JSON shows a translated error and recovers', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const JsonViewer('oops, not json')));
      expect(
        find.textContaining('Invalid JSON: Failed to parse JSON'),
        findsOneWidget,
      );

      // Valid input afterwards must clear the old error.
      await tester.pumpWidget(_app(const JsonViewer('{"b": 2}')));
      expect(find.textContaining('Invalid JSON'), findsNothing);
      expect(find.textContaining('Object'), findsOneWidget);
    });

    testWidgets('a stale async parse does not overwrite newer input', (
      tester,
    ) async {
      // Large invalid text parses to null off-thread...
      await tester.pumpWidget(_app(JsonViewer('x' * 20000)));
      expect(find.text('Parsing JSON...'), findsOneWidget);

      // ...but the input changes before it completes.
      await tester.pumpWidget(_app(const JsonViewer('{"b": 2}')));
      await _waitForIsolate(tester);

      expect(find.textContaining('Invalid JSON'), findsNothing);
      expect(find.textContaining('Object'), findsOneWidget);
    });

    testWidgets('disposing during an async parse does not throw', (
      tester,
    ) async {
      await tester.pumpWidget(_app(JsonViewer(_largeJson())));
      await tester.pumpWidget(_app(const SizedBox()));
      await _waitForIsolate(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('value colors differ per brightness and stay legible', (
      tester,
    ) async {
      Future<Color?> numberColor(ThemeData theme) async {
        await tester.pumpWidget(
          _app(
            const JsonViewer({'n': 42}, initiallyExpanded: true),
            theme: theme,
          ),
        );
        await tester.pumpAndSettle(); // let the theme transition finish
        return tester.widget<Text>(find.text('42')).style?.color;
      }

      final light = await numberColor(ThemeData.light());
      final dark = await numberColor(ThemeData.dark());
      expect(light, isNot(dark));
      expect(_contrast(light!, Colors.white), greaterThan(4.0));
      expect(_contrast(dark!, const Color(0xFF121212)), greaterThan(4.5));
    });
  });

  group('XmlViewer', () {
    testWidgets('changing body resets a previous parse error', (tester) async {
      await tester.pumpWidget(_app(const XmlViewer('<a><b></a>')));
      expect(find.textContaining('Invalid XML'), findsOneWidget);

      await tester.pumpWidget(_app(const XmlViewer('<a><b>1</b></a>')));
      expect(find.textContaining('Invalid XML'), findsNothing);

      // Empty body also clears state instead of keeping the old document.
      await tester.pumpWidget(_app(const XmlViewer('')));
      expect(find.textContaining('Invalid XML'), findsNothing);
    });

    testWidgets('disposing during an async parse does not throw', (
      tester,
    ) async {
      await tester.pumpWidget(_app(XmlViewer(_largeXml())));
      expect(find.text('Parsing XML...'), findsOneWidget);
      await tester.pumpWidget(_app(const SizedBox()));
      await _waitForIsolate(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a stale async parse does not overwrite newer input', (
      tester,
    ) async {
      await tester.pumpWidget(_app(XmlViewer(_largeXml())));
      await tester.pumpWidget(
        _app(const XmlViewer('<only><one>1</one></only>')),
      );
      await _waitForIsolate(tester);
      expect(find.text('Parsing XML...'), findsNothing);
      expect(find.textContaining('only'), findsWidgets);
      expect(find.textContaining('value-0'), findsNothing);
    });

    testWidgets('empty leaf is translated', (tester) async {
      await tester.pumpWidget(_app(const XmlViewer('<a><b/></a>')));
      expect(find.text('(empty)'), findsOneWidget);
    });
  });

  group('NetSightJsonHighlight palette', () {
    Set<Color?> colors(Brightness brightness) {
      final result = <Color?>{};
      void walk(InlineSpan span) {
        if (span is TextSpan) {
          result.add(span.style?.color);
          span.children?.forEach(walk);
        }
      }

      for (final span in NetSightJsonHighlight.buildJsonSpans(
        '{\n  "k": "v",\n  "n": 1,\n  "b": true\n}',
        brightness: brightness,
      )) {
        walk(span);
      }
      return result;
    }

    test('light keeps the Racoon palette', () {
      expect(
        colors(Brightness.light),
        containsAll([
          Colors.purple[700],
          Colors.green[700],
          Colors.blue[700],
          Colors.orange[700],
        ]),
      );
    });

    test('dark uses lighter shades', () {
      expect(
        colors(Brightness.dark),
        containsAll([
          Colors.purple[200],
          Colors.green[300],
          Colors.blue[300],
          Colors.orange[300],
        ]),
      );
      expect(colors(Brightness.dark), isNot(contains(Colors.purple[700])));
    });

    testWidgets('widget follows the theme brightness', (tester) async {
      await tester.pumpWidget(
        _app(
          const NetSightJsonHighlight(text: '{\n  "k": 1\n}'),
          theme: ThemeData.dark(),
        ),
      );
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      final span = editable.controller.buildTextSpan(
        context: tester.element(find.byType(EditableText)),
        withComposing: false,
      );
      final found = <Color?>{};
      void walk(InlineSpan s) {
        if (s is TextSpan) {
          found.add(s.style?.color);
          s.children?.forEach(walk);
        }
      }

      walk(span);
      expect(found, contains(Colors.purple[200]));
    });
  });

  group('call list item labels', () {
    NetSightHttpCall call() => NetSightHttpCall(1)
      ..loading = false
      ..method = 'GET'
      ..endpoint = '/x'
      ..server = 'example.com'
      ..isDuplicate = true
      ..isReplay = true
      ..tag = 'smoke'
      ..response = (NetSightHttpResponse()..status = -1);

    Color? labelColor(WidgetTester tester, String contains) =>
        tester.widget<Text>(find.textContaining(contains)).style?.color;

    testWidgets('label colors are legible on a light surface', (tester) async {
      await tester.pumpWidget(
        _app(CallListItemWidget(call(), (_) {}), theme: ThemeData.light()),
      );
      for (final label in ['DUPLICATE', 'Replay', 'TAG']) {
        final color = labelColor(tester, label)!;
        expect(_contrast(color, Colors.white), greaterThan(4.0), reason: label);
      }
      expect(labelColor(tester, 'DUPLICATE'), isNot(NetSightAppTheme.yellow));
    });

    testWidgets('dark surface keeps the brand colors', (tester) async {
      await tester.pumpWidget(
        _app(CallListItemWidget(call(), (_) {}), theme: ThemeData.dark()),
      );
      expect(labelColor(tester, 'DUPLICATE'), NetSightAppTheme.yellow);
      expect(labelColor(tester, 'TAG'), NetSightAppTheme.blue);
    });

    testWidgets('status and missing time are translated', (tester) async {
      await tester.pumpWidget(_app(CallListItemWidget(call(), (_) {})));
      expect(find.text('ERR'), findsOneWidget);
      expect(find.text('n/a'), findsOneWidget);
    });
  });

  testWidgets('NetSightCopyHelper does not throw without a Material ancestor', (
    tester,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => null,
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    late BuildContext captured;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox();
          },
        ),
      ),
    );

    expect(
      () => NetSightCopyHelper.copy(captured, 'text', 'thing'),
      returnsNormally,
    );
    expect(
      () => NetSightCopyHelper.copy(captured, '', 'thing'),
      returnsNormally,
    );
  });
}
