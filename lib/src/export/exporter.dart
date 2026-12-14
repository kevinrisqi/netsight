import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:material_ui/material_ui.dart';

abstract interface class Exporter {
  /// Returns the file extension this exporter produces (e.g. 'txt', 'har').
  String get fileExtension;

  /// Generates the full export content as a string. Sections hidden by
  /// [visibility] are left out of the output.
  Future<String> generate({
    required BuildContext? context,
    required List<NetSightHttpCall> calls,
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  });
}
