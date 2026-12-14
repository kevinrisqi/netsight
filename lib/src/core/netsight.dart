import 'package:flutter/widgets.dart';
import 'package:netsight/src/core/netsight_adapter.dart';
import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/model/netsight_configuration.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/model/netsight_log.dart';
import 'package:netsight/src/utils/utils.dart';

class NetSight {
  /// NetSight core instance
  late final NetSightCore _netsightCore;

  /// Creates netsight instance.
  NetSight({NetSightConfiguration? configuration}) {
    _netsightCore = NetSightCore(
      configuration: configuration ?? NetSightConfiguration(),
    );
  }

  /// The core this instance drives, for widgets such as `NetSightOverlayButton`.
  NetSightCore get core => _netsightCore;

  /// Set custom navigation key. This will help if there's route library.
  void setNavigatorKey(GlobalKey<NavigatorState> navigatorKey) {
    _netsightCore.setNavigatorKey(navigatorKey);
  }

  /// Get currently used navigation key
  GlobalKey<NavigatorState>? getNavigatorKey() =>
      _netsightCore.configuration.navigatorKey;

  /// Opens Http calls inspector. This will navigate user to the new fullscreen
  /// page where all listened http calls can be viewed.
  void showInspector() => _netsightCore.navigateToCallListScreen();

  /// Manually shows or ensures the floating overlay bubble is displayed.
  void showOverlayBubble() => _netsightCore.showOverlayBubble();

  /// Removes or hides the floating overlay bubble.
  void hideOverlayBubble() => _netsightCore.hideOverlayBubble();

  /// Returns true if the floating overlay bubble is currently mounted.
  bool get isOverlayBubbleVisible => _netsightCore.isOverlayBubbleVisible;

  /// Handle generic http call. Can be used to any http client.
  void addHttpCall(NetSightHttpCall netsightHttpCall) {
    if (netsightHttpCall.request == null || netsightHttpCall.response == null) {
      NetSightUtils.log(
        'NetSight: http call ${netsightHttpCall.id} has no request or '
        'response, using empty defaults',
      );
      netsightHttpCall
        ..request ??= NetSightHttpRequest()
        ..response ??= NetSightHttpResponse();
    }

    _netsightCore.addCall(netsightHttpCall);
  }

  /// Adds new log to NetSight logger.
  void addLog(NetSightLog log) => _netsightCore.addLog(log);

  /// Adds list of logs to NetSight logger
  void addLogs(List<NetSightLog> logs) => _netsightCore.addLogs(logs);

  /// Returns flag which determines whether inspector is opened
  bool get isInspectorOpened => _netsightCore.isInspectorOpened;

  /// Adds new adapter to NetSight.
  void addAdapter(NetSightAdapter adapter) => adapter.injectCore(_netsightCore);

  /// Tag the next [maxCalls] HTTP requests with [tag].
  /// If [maxCalls] is not provided, tags all subsequent calls until [clearTag] is called.
  void tag({required String tag, int? maxCalls}) =>
      _netsightCore.tagService.tag(tag: tag, maxCalls: maxCalls);

  /// Clear the active tag.
  void clearTag() => _netsightCore.tagService.clearTag();
}
