import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as material_ui;

import 'package:netsight/src/ui/calls_list/model/calls_list_filter.dart';
import 'package:netsight/src/ui/calls_list/widget/filter_dialog.dart';
import 'package:netsight/src/ui/common/netsight_general_dialog.dart';
import 'package:netsight/src/ui/common/page.dart';
import 'package:netsight/src/ui/common/theme.dart';

/// The brightness NetSight applied to the [BasePage] subtree.
///
/// NetSight builds its UI with material_ui, so its theme is read back with
/// material_ui's [material_ui.Theme.of] — the same lookup NetSight widgets
/// use. (flutter/material's `Theme.of` cannot see a material_ui `Theme`.)
Brightness _netsightBrightness(WidgetTester tester) {
  final context = tester.element(find.byKey(_probeKey));
  return material_ui.Theme.of(context).brightness;
}

const _probeKey = ValueKey('theme-probe');

Widget _probeChild() {
  return const BasePage(child: SizedBox.shrink(key: _probeKey));
}

Future<void> _pumpBasePage(
  WidgetTester tester, {
  required ThemeMode themeMode,
  ThemeData? theme,
  ThemeData? darkTheme,
  bool platformDark = false,
}) async {
  tester.platformDispatcher.platformBrightnessTestValue = platformDark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  await tester.pumpWidget(
    MaterialApp(
      themeMode: themeMode,
      theme: theme ?? ThemeData.light(),
      darkTheme: darkTheme ?? ThemeData.dark(),
      home: _probeChild(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('NetSight follows the host app theme mode', () {
    testWidgets('forced light wins over a dark OS', (tester) async {
      await _pumpBasePage(
        tester,
        themeMode: ThemeMode.light,
        platformDark: true,
      );

      expect(_netsightBrightness(tester), Brightness.light);
    });

    testWidgets('forced dark wins over a light OS', (tester) async {
      await _pumpBasePage(
        tester,
        themeMode: ThemeMode.dark,
        platformDark: false,
      );

      expect(_netsightBrightness(tester), Brightness.dark);
    });

    testWidgets('system mode follows the OS (dark)', (tester) async {
      await _pumpBasePage(
        tester,
        themeMode: ThemeMode.system,
        platformDark: true,
      );

      expect(_netsightBrightness(tester), Brightness.dark);
    });

    testWidgets('system mode follows the OS (light)', (tester) async {
      await _pumpBasePage(
        tester,
        themeMode: ThemeMode.system,
        platformDark: false,
      );

      expect(_netsightBrightness(tester), Brightness.light);
    });

    testWidgets('switching the app themeMode rebuilds the open NetSight page', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      Widget app(ThemeMode mode) => MaterialApp(
        themeMode: mode,
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        home: _probeChild(),
      );

      await tester.pumpWidget(app(ThemeMode.dark));
      await tester.pumpAndSettle();
      expect(_netsightBrightness(tester), Brightness.dark);

      await tester.pumpWidget(app(ThemeMode.light));
      await tester.pumpAndSettle();
      expect(_netsightBrightness(tester), Brightness.light);
    });

    testWidgets(
      'the host font and primary color are not inherited by NetSight',
      (tester) async {
        const hostPrimary = Color(0xff123456);

        await _pumpBasePage(
          tester,
          themeMode: ThemeMode.dark,
          platformDark: false,
          theme: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(primary: hostPrimary),
            textTheme: ThemeData.light().textTheme.apply(
              fontFamily: 'NoSuchHostFont',
            ),
          ),
          darkTheme: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(primary: hostPrimary),
            textTheme: ThemeData.dark().textTheme.apply(
              fontFamily: 'NoSuchHostFont',
            ),
          ),
        );

        final context = tester.element(find.byKey(_probeKey));
        final theme = material_ui.Theme.of(context);

        expect(theme.brightness, Brightness.dark);
        expect(theme.colorScheme.primary, NetSightAppTheme.lightRed);
        expect(theme.textTheme.bodyMedium?.fontFamily, isNot('NoSuchHostFont'));
      },
    );

    testWidgets('a filter dialog opened from a dark app is dark', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(
        MaterialApp(
          themeMode: ThemeMode.dark,
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => NetSightGeneralDialog.showNetSightDialog<void>(
                  context: context,
                  builder: (_) => const FilterDialog(filter: CallsListFilter()),
                ),
                child: const Text('Open filter'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open filter'));
      await tester.pumpAndSettle();

      expect(find.byType(FilterDialog), findsOneWidget);
      final context = tester.element(find.byType(FilterDialog));
      expect(material_ui.Theme.of(context).brightness, Brightness.dark);
    });
  });

  group('material_ui host apps', () {
    Future<void> pumpMaterialUiHost(
      WidgetTester tester, {
      required material_ui.ThemeMode themeMode,
      required bool platformDark,
    }) async {
      tester.platformDispatcher.platformBrightnessTestValue = platformDark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(
        material_ui.MaterialApp(
          themeMode: themeMode,
          theme: material_ui.ThemeData.light(),
          darkTheme: material_ui.ThemeData.dark(),
          home: _probeChild(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('forced light wins over a dark OS', (tester) async {
      await pumpMaterialUiHost(
        tester,
        themeMode: material_ui.ThemeMode.light,
        platformDark: true,
      );

      expect(_netsightBrightness(tester), Brightness.light);
    });

    testWidgets('forced dark wins over a light OS', (tester) async {
      await pumpMaterialUiHost(
        tester,
        themeMode: material_ui.ThemeMode.dark,
        platformDark: false,
      );

      expect(_netsightBrightness(tester), Brightness.dark);
    });

    testWidgets('the nearest app theme wins when both libraries are nested', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: material_ui.Theme(
            data: material_ui.ThemeData.dark(),
            child: _probeChild(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_netsightBrightness(tester), Brightness.dark);
    });
  });
}
