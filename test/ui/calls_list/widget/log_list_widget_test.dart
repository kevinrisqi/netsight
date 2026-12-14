import 'package:netsight/src/model/netsight_log.dart';
import 'package:netsight/src/services/logger/netsight_logger.dart';
import 'package:netsight/src/ui/calls_list/widget/logs_screen.dart';

import '../../../utils/test_helper.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Finder logText(String text) => find.byWidgetPredicate(
  (widget) => widget is RichText && widget.text.toPlainText().contains(text),
);

bool hasHighlightedSpan(InlineSpan span) {
  if (span is! TextSpan) return false;
  if (span.style?.backgroundColor != null) return true;
  return span.children?.any(hasHighlightedSpan) ?? false;
}

void main() {
  late NetSightLogger logger;
  late ScrollController scrollController;
  final base = DateTime(2026, 2, 1, 10);

  setUp(() async {
    logger = NetSightLogger(maximumSize: 100);
    logger.addAll([
      NetSightLog(
        message: 'alpha debug',
        level: DiagnosticLevel.debug,
        tag: 'alphaTag',
        timestamp: base,
      ),
      NetSightLog(
        message: 'beta info',
        level: DiagnosticLevel.info,
        tag: 'betaTag',
        timestamp: base.add(const Duration(seconds: 1)),
      ),
      NetSightLog(
        message: 'gamma warning',
        level: DiagnosticLevel.warning,
        tag: 'gammaTag',
        timestamp: base.add(const Duration(seconds: 2)),
      ),
      NetSightLog(
        message: 'delta error',
        level: DiagnosticLevel.error,
        tag: 'deltaTag',
        timestamp: base.add(const Duration(seconds: 3)),
      ),
      NetSightLog(
        message: 'failure happened',
        level: DiagnosticLevel.error,
        error: 'SecretFailure',
        timestamp: base.add(const Duration(seconds: 4)),
      ),
    ]);
    scrollController = ScrollController();
  });

  Future<void> pumpLogsScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      TestHelper.wrapWithMaterialApp(
        LogsScreen(scrollController: scrollController, netsightLogger: logger),
      ),
    );
    await tester.pumpAndSettle();
  }

  tearDown(() {
    scrollController.dispose();
  });

  testWidgets('level chips filter visible logs and update the count', (
    tester,
  ) async {
    await pumpLogsScreen(tester);

    expect(find.text('Visible: 5 / 5'), findsOneWidget);
    expect(logText('alpha debug'), findsOneWidget);
    expect(find.byTooltip('Copy log'), findsNWidgets(5));

    await tester.tap(find.text('Debug'));
    await tester.pumpAndSettle();

    expect(logText('alpha debug'), findsNothing);
    expect(logText('beta info'), findsOneWidget);
    expect(find.text('Visible: 4 / 5'), findsOneWidget);

    await tester.tap(find.text('Info'));
    await tester.tap(find.text('Warning'));
    await tester.tap(find.text('Error'));
    await tester.pumpAndSettle();

    expect(logText('alpha debug'), findsNothing);
    expect(find.text('Visible: 0 / 5'), findsOneWidget);
    expect(find.text('No logs match the current filters'), findsOneWidget);
  });

  testWidgets('search matches message, tag and error text case-insensitively', (
    tester,
  ) async {
    await pumpLogsScreen(tester);

    await tester.enterText(find.byType(TextField), 'GAMMA');
    await tester.pumpAndSettle();

    expect(logText('gamma warning'), findsOneWidget);
    expect(logText('alpha debug'), findsNothing);
    expect(find.text('Visible: 1 / 5'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'betatag');
    await tester.pumpAndSettle();

    expect(logText('beta info'), findsOneWidget);
    expect(logText('gamma warning'), findsNothing);

    await tester.enterText(find.byType(TextField), 'SECRETFAILURE');
    await tester.pumpAndSettle();

    expect(logText('failure happened'), findsOneWidget);
    expect(logText('beta info'), findsNothing);
  });

  testWidgets('search matches are highlighted', (tester) async {
    await pumpLogsScreen(tester);

    await tester.enterText(find.byType(TextField), 'gamma');
    await tester.pumpAndSettle();

    final richTexts = tester.widgetList<RichText>(find.byType(RichText));
    expect(richTexts.any((text) => hasHighlightedSpan(text.text)), isTrue);
  });

  testWidgets('search highlight keeps dark text on the yellow background', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        localizationsDelegates: const [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en', 'US')],
        home: Scaffold(
          body: LogsScreen(
            scrollController: scrollController,
            netsightLogger: logger,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'gamma');
    await tester.pumpAndSettle();

    final highlighted = <TextSpan>[];
    void collect(InlineSpan span) {
      if (span is! TextSpan) return;
      if (span.style?.backgroundColor != null) highlighted.add(span);
      span.children?.forEach(collect);
    }

    for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
      collect(rich.text);
    }
    expect(highlighted, isNotEmpty);
    for (final span in highlighted) {
      expect(span.style?.color, Colors.black87);
    }
  });
}
