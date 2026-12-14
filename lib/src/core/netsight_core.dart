import 'dart:async' show FutureOr, StreamSubscription;

import 'package:netsight/src/services/logger/netsight_console_printer.dart';
import 'package:netsight/src/services/storage/netsight_storage.dart';
import 'package:netsight/src/utils/utils.dart';
import 'package:netsight/src/export/exporter.dart';
import 'package:netsight/src/export/export_service.dart';
import 'package:netsight/src/utils/operating_system.dart';
import 'package:netsight/src/services/replay/replay_service.dart';
import 'package:netsight/src/services/replay/replay_snapshot_store.dart';
import 'package:netsight/src/services/tag/netsight_tag_service.dart';
import 'package:netsight/src/services/duplicate/netsight_duplicate_detector.dart';
import 'package:netsight/src/services/overlay/netsight_overlay_service.dart';
import 'package:netsight/src/services/redaction/netsight_redaction_service.dart';
import 'package:netsight/src/services/visibility/netsight_visibility_service.dart';
import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/services/vm/netsight_vm_service.dart';
import 'package:netsight/src/model/netsight_configuration.dart';
import 'package:netsight/src/model/netsight_details_view.dart';
import 'package:netsight/src/model/export_result.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_error.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/model/netsight_log.dart';
import 'package:netsight/src/ui/common/navigation.dart';
import 'package:netsight/src/services/shake_detector/shake_detector.dart';
import 'package:material_ui/material_ui.dart';

class NetSightCore {
  /// Configuration of NetSight
  late NetSightConfiguration _configuration;

  /// Detector used to detect device shakes
  ShakeDetector? _shakeDetector;

  /// Subscription for call changes
  StreamSubscription<List<NetSightHttpCall>>? _callsSubscription;

  /// Flag used to determine whether is inspector opened
  bool _isInspectorOpened = false;

  /// Notifies listeners when the inspector opens or closes.
  final ValueNotifier<bool> inspectorOpenedListenable = ValueNotifier(false);

  late final ReplayService _replayService;

  /// Raw (pre-redaction) request data kept in memory only, so calls can be
  /// replayed faithfully. Never exposed to the UI or to exports.
  final NetSightReplaySnapshotStore _replaySnapshots =
      NetSightReplaySnapshotStore();

  /// Whether [dispose] was called.
  bool _isDisposed = false;

  late final NetSightTagService tagService;

  late final NetSightOverlayService _overlayService;

  late final NetSightRedactionService _redactionService;

  late final NetSightVisibilityService _visibilityService;

  /// Runtime visibility toggles used by the inspector UI.
  late final NetSightVisibilityController visibility;

  /// Presentation shared by the Request and Response tabs. Seeded from
  /// [NetSightConfiguration.detailsView] and kept while the inspector is open.
  late final ValueNotifier<NetSightDetailsView> detailsView;

  /// Creates netsight core instance
  NetSightCore({required NetSightConfiguration configuration}) {
    _configuration = configuration;
    _replayService = ReplayService(this, snapshots: _replaySnapshots);
    tagService = NetSightTagService();
    _overlayService = NetSightOverlayService();
    _redactionService = NetSightRedactionService(configuration: _configuration);
    _visibilityService = NetSightVisibilityService(
      visibility: _configuration.visibility,
    );
    visibility = NetSightVisibilityController(_configuration.visibility);
    detailsView = ValueNotifier<NetSightDetailsView>(_configuration.detailsView);

    _subscribeToCallChanges();

    _configuration.notificationAdapter?.configure(
      openInspectorCallback: navigateToCallListScreen,
    );

    if (_configuration.showInspectorOnShake) {
      if (OperatingSystem.isAndroid || OperatingSystem.isIOS) {
        _shakeDetector = ShakeDetector.autoStart(
          onPhoneShake: navigateToCallListScreen,
          shakeThresholdGravity: 4,
        );
      }
    }

    NetSightVmService.register(this);
  }

  /// Returns current configuration
  NetSightConfiguration get configuration => _configuration;

  /// Set custom navigation key. This will help if there's route library.
  void setNavigatorKey(GlobalKey<NavigatorState> navigatorKey) {
    _configuration = _configuration.copyWith(navigatorKey: navigatorKey);
    if (_configuration.showOverlayBubble) {
      final overlay = navigatorKey.currentState?.overlay;
      _overlayService.ensureInserted(overlayState: overlay, core: this);
    }
  }

  /// Manually shows or ensures the floating overlay bubble is displayed.
  void showOverlayBubble() {
    final overlay = _configuration.navigatorKey?.currentState?.overlay;
    _overlayService.ensureInserted(overlayState: overlay, core: this);
  }

  /// Removes or hides the floating overlay bubble.
  void hideOverlayBubble() {
    _overlayService.remove();
  }

  /// Returns true if the floating overlay bubble is currently mounted.
  bool get isOverlayBubbleVisible => _overlayService.isInserted;

  /// Dispose subjects and subscriptions
  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    NetSightVmService.unregister(this);
    _replaySnapshots.clear();
    _shakeDetector?.stopListening();
    _overlayService.remove();
    _configuration.notificationAdapter?.dispose();
    _unsubscribeFromCallChanges();
    visibility.dispose();
    detailsView.dispose();
    inspectorOpenedListenable.dispose();
  }

  /// Called when calls has been updated
  Future<void> _onCallsChanged(List<NetSightHttpCall>? calls) async {
    if (_configuration.showOverlayBubble) {
      final overlay = _configuration.navigatorKey?.currentState?.overlay;
      _overlayService.ensureInserted(overlayState: overlay, core: this);
    }

    if (_configuration.notificationAdapter != null &&
        calls != null &&
        calls.isNotEmpty) {
      final BuildContext? context = getContext();
      if (context != null) {
        try {
          final NetSightStats stats = _configuration.netsightStorage
              .getStats();
          await _configuration.notificationAdapter?.showStatsNotification(
            context: context,
            stats: stats,
          );
        } catch (error) {
          NetSightUtils.log('NetSight failed to show notification: $error');
        }
      }
    }
  }

  /// Opens Http calls inspector. This will navigate user to the new fullscreen
  /// page where all listened http calls can be viewed.
  Future<void> navigateToCallListScreen() async {
    if (_isDisposed) {
      return;
    }
    final BuildContext? context = getContext();
    if (context == null) {
      NetSightUtils.log(
        'Cant start NetSight HTTP Inspector. Please add NavigatorKey to your '
        'application',
      );
      return;
    }
    if (!_isInspectorOpened) {
      _isInspectorOpened = true;
      inspectorOpenedListenable.value = true;
      _overlayService.markNeedsBuild();
      try {
        await Navigation.navigateToCallsList(core: this);
      } finally {
        _isInspectorOpened = false;
        if (!_isDisposed) {
          inspectorOpenedListenable.value = false;
          _overlayService.markNeedsBuild();
        }
      }
    }
  }

  /// Get context from navigator key. Used to open inspector route.
  BuildContext? getContext() =>
      _configuration.navigatorKey?.currentState?.overlay?.context;

  /// Add netsight http call to calls subject
  FutureOr<void> addCall(NetSightHttpCall call) {
    // Replays are triggered by the inspector and must not use up a pending tag.
    if (!call.isReplay) {
      call.tag = tagService.consumeTag();
    }
    _captureReplaySnapshot(call);
    _redactionService.redactCall(call);
    _visibilityService.hideCall(call);
    // Inspected after redaction so the call is compared the same way as the
    // already stored (redacted) ones.
    if (_configuration.detectDuplicates) {
      NetSightDuplicateDetector.inspect(
        newCall: call,
        existingCalls: getCalls(),
        window: _configuration.duplicateDetectionWindow,
      );
    }
    return _configuration.netsightStorage.addCall(call);
  }

  /// Add error to existing netsight http call
  FutureOr<void> addError(NetSightHttpError error, int requestId) {
    // Error text may embed the full URL (with secret query parameters).
    final dynamic rawError = error.error;
    if (_redactionService.isEnabled && rawError != null) {
      final text = rawError.toString();
      final redacted = _redactionService.redactText(text);
      if (redacted != text) {
        error.error = redacted;
      }
    }
    return _configuration.netsightStorage.addError(error, requestId);
  }

  /// Add response to existing netsight http call
  FutureOr<void> addResponse(NetSightHttpResponse response, int requestId) {
    _redactionService.redactResponse(response);
    _visibilityService.hideResponse(response);
    final result = _configuration.netsightStorage.addResponse(
      response,
      requestId,
    );

    if (_configuration.consoleLogging.enabled) {
      final call = selectCall(requestId);
      if (call != null) {
        NetSightConsolePrinter.printCall(call, _configuration.consoleLogging);
      }
    }

    return result;
  }

  /// Remove all calls from calls subject
  FutureOr<void> removeCalls() {
    _replaySnapshots.clear();
    return _configuration.netsightStorage.removeCalls();
  }

  /// Selects call with given [requestId]. It may return null.
  @protected
  NetSightHttpCall? selectCall(int requestId) =>
      _configuration.netsightStorage.selectCall(requestId);

  /// Returns stream which returns list of HTTP calls
  Stream<List<NetSightHttpCall>> get callsStream =>
      _configuration.netsightStorage.callsStream;

  /// Returns all stored HTTP calls.
  List<NetSightHttpCall> getCalls() =>
      _configuration.netsightStorage.getCalls();

  /// Export all calls using [exporter].
  Future<ExportResult> exportCalls({
    required BuildContext context,
    required Exporter exporter,
  }) => ExportService.exportCalls(
    context: context,
    calls: getCalls(),
    exporter: exporter,
    visibility: visibility.effective,
  );

  /// Replays given [originalCall].
  Future<void> replayCall({
    required NetSightHttpCall originalCall,
    required BuildContext context,
  }) => _replayService.replayCall(originalCall: originalCall, context: context);

  /// Adds new log to NetSight logger.
  void addLog(NetSightLog log) =>
      _configuration.netsightLogger.add(_redactionService.redactLog(log));

  /// Adds list of logs to NetSight logger
  void addLogs(List<NetSightLog> logs) => _configuration.netsightLogger.addAll(
    _redactionService.isEnabled
        ? logs.map(_redactionService.redactLog).toList()
        : logs,
  );

  /// Returns flag which determines whether inspector is opened
  bool get isInspectorOpened => _isInspectorOpened;

  /// Keeps the raw request of [call] for replay. Capture problems must never
  /// prevent the call from being stored.
  void _captureReplaySnapshot(NetSightHttpCall call) {
    try {
      _replaySnapshots.capture(
        call,
        maxCalls: _configuration.netsightStorage.maxCallsCount,
      );
    } catch (error) {
      NetSightUtils.log('NetSight failed to keep replay data: $error');
    }
  }

  /// Subscribes to storage for call changes.
  void _subscribeToCallChanges() {
    _callsSubscription = _configuration.netsightStorage.callsStream.listen(
      _onCallsChanged,
    );
  }

  /// Unsubscribes storage for call changes.
  void _unsubscribeFromCallChanges() {
    _callsSubscription?.cancel();
    _callsSubscription = null;
  }
}
