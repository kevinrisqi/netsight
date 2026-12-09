import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/ui/call_details/page/call_details_page.dart';
import 'package:netsight/src/ui/calls_list/page/calls_list_page.dart';
import 'package:netsight/src/ui/settings/page/settings_page.dart';
import 'package:netsight/src/ui/stats/stats_page.dart';
import 'package:material_ui/material_ui.dart';

/// Simple navigation helper class for NetSight.
class Navigation {
  /// Navigates to calls list page.
  static Future<void> navigateToCallsList({required NetSightCore core}) {
    return _navigateToPage(
      core: core,
      child: CallsListPage(core: core),
    );
  }

  /// Navigates to call details page.
  static Future<void> navigateToCallDetails({
    required NetSightHttpCall call,
    required NetSightCore core,
  }) {
    return _navigateToPage(
      core: core,
      child: CallDetailsPage(call: call, core: core),
    );
  }

  /// Navigates to settings page.
  static Future<void> navigateToSettings({required NetSightCore core}) {
    return _navigateToPage(
      core: core,
      child: SettingsPage(core: core),
    );
  }

  /// Navigates to stats page.
  static Future<void> navigateToStats({required NetSightCore core}) {
    return _navigateToPage(core: core, child: StatsPage(core));
  }

  /// Common helper method which checks whether context is available for
  /// navigation and navigates to a specific page.
  static Future<void> _navigateToPage({
    required NetSightCore core,
    required Widget child,
  }) {
    var context = core.getContext();
    if (context == null) {
      throw StateError("Context is null in NetSightCore.");
    }
    return Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => child),
    );
  }
}
