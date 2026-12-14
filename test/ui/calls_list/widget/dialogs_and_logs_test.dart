
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:netsight/src/model/netsight_log.dart';
import 'package:netsight/src/services/logger/netsight_logger.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_filter.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_sort_option.dart';
import 'package:netsight/src/ui/calls_list/widget/filter_dialog.dart';
import 'package:netsight/src/ui/calls_list/widget/logs_screen.dart';
import 'package:netsight/src/ui/calls_list/widget/sort_dialog.dart';

import '../../../utils/test_helper.dart';

class _MockLogger extends Mock implements NetSightLogger {}

Widget _app(Widget child, {required ThemeMode mode}) => MaterialApp(
  themeMode: mode,
  theme: ThemeData.light(),
  darkTheme: ThemeData.dark(),
  localizationsDelegates: const [
    DefaultMaterialLocalizations.delegate,
    DefaultWidgetsLocalizations.delegate,
  ],
  supportedLocales: const [Locale('en', 'US')],
  home: Scaffold(body: child),
);

void main() {
  group('dialog selection state', () {
    testWidgets('SortDialog keeps the selection across theme rebuilds', (
      tester,
    ) async {
      Widget dialog(ThemeMode mode) => _app(
        const SortDialog(
          sortOption: CallsListSortOption.time,
          sortAscending: false,
        ),
        mode: mode,
      );

      await tester.pumpWidget(dialog(ThemeMode.light));
      await tester.tap(find.text('Endpoint'));
      await tester.pump();
      await tester.tap(find.byType(Switch));
      await tester.pump();

      // A theme change rebuilds the dialog.
      await tester.pumpWidget(dialog(ThemeMode.dark));
      await tester.pumpAndSettle();

      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      final group = tester.widget<RadioGroup<CallsListSortOption>>(
        find.byType(RadioGroup<CallsListSortOption>),
      );
      expect(group.groupValue, CallsListSortOption.endpoint);
    });

    testWidgets('FilterDialog keeps the selection across theme rebuilds', (
      tester,
    ) async {
      Widget dialog(ThemeMode mode) =>
          _app(const FilterDialog(filter: CallsListFilter()), mode: mode);

      await tester.pumpWidget(dialog(ThemeMode.light));
      await tester.tap(find.byKey(const ValueKey('filter-method-post')));
      await tester.pump();

      await tester.pumpWidget(dialog(ThemeMode.dark));
      await tester.pumpAndSettle();

      final chip = tester.widget<FilterChip>(
        find.byKey(const ValueKey('filter-method-post')),
      );
      expect(chip.selected, isTrue);
    });
  });

  group('LogsScreen', () {
    testWidgets('raw logs are fetched once, not on every rebuild', (
      tester,
    ) async {
      final logger = _MockLogger();
      var fetches = 0;
      when(() => logger.getAndroidRawLogs()).thenAnswer((_) async {
        fetches++;
        return 'raw line $fetches';
      });
      final controller = ScrollController();
      addTearDown(controller.dispose);

      Widget screen({int revision = 0}) => TestHelper.wrapWithMaterialApp(
        LogsScreen(
          scrollController: controller,
          netsightLogger: logger,
          isAndroidRawLogsEnabled: true,
          rawLogsRevision: revision,
        ),
      );

      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();
      expect(fetches, 1);
      expect(find.text('raw line 1'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tester.pumpWidget(screen());
        await tester.pump();
      }
      expect(fetches, 1);

      // An explicit refresh reloads.
      await tester.pumpWidget(screen(revision: 1));
      await tester.pumpAndSettle();
      expect(fetches, 2);
      expect(find.text('raw line 2'), findsOneWidget);
    });

    testWidgets('search text and filters survive tab switches', (tester) async {
      final logger = NetSightLogger(maximumSize: 100)
        ..add(
          NetSightLog(
            message: 'alpha',
            level: DiagnosticLevel.info,
            timestamp: DateTime(2026),
          ),
        );
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(
          DefaultTabController(
            length: 2,
            child: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: 'logs'),
                    Tab(text: 'other'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      LogsScreen(
                        scrollController: controller,
                        netsightLogger: logger,
                      ),
                      const Center(child: Text('other tab')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'alp');
      await tester.pump();

      await tester.tap(find.text('other'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('logs'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextField, 'alp'), findsOneWidget);
    });
  });
}
