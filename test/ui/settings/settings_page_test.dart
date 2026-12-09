import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/ui/settings/page/settings_page.dart';

import '../../utils/test_helper.dart';

void main() {
  group('SettingsPage', () {
    testWidgets('switch toggles a runtime hidden section', (tester) async {
      final core = NetSightCore(
        configuration: NetSightConfiguration(showInspectorOnShake: false),
      );
      addTearDown(core.dispose);

      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(SettingsPage(core: core)),
      );

      const key = ValueKey<NetSightVisibilitySection>(
        NetSightVisibilitySection.hideResponseBody,
      );
      final tile = find.byKey(key);
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);

      await tester.tap(
        find.descendant(of: tile, matching: find.byType(Switch)),
      );
      await tester.pump();

      expect(core.visibility.value.hideResponseBody, isTrue);
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      expect(
        core.visibility.isHidden(NetSightVisibilitySection.hideResponseBody),
        isTrue,
      );
    });

    testWidgets('capture-time hidden switches are locked', (tester) async {
      final core = NetSightCore(
        configuration: NetSightConfiguration(
          showInspectorOnShake: false,
          visibility: const NetSightVisibilityConfig(hideResponseHeaders: true),
        ),
      );
      addTearDown(core.dispose);

      await tester.pumpWidget(
        TestHelper.wrapWithMaterialApp(SettingsPage(core: core)),
      );

      const key = ValueKey<NetSightVisibilitySection>(
        NetSightVisibilitySection.hideResponseHeaders,
      );
      final tile = find.byKey(key);
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      expect(tester.widget<SwitchListTile>(tile).onChanged, isNull);
      expect(find.text('Hidden at capture time'), findsOneWidget);

      await tester.tap(
        find.descendant(of: tile, matching: find.byType(Switch)),
      );
      await tester.pump();

      expect(core.visibility.value.hideResponseHeaders, isTrue);
    });
  });
}
