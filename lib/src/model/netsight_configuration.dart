import 'package:netsight/src/model/netsight_console_log_config.dart';
import 'package:netsight/src/services/logger/netsight_logger.dart';
import 'package:netsight/src/services/notification/netsight_notification_adapter.dart';
import 'package:netsight/src/model/netsight_details_view.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/services/storage/netsight_memory_storage.dart';
import 'package:netsight/src/services/storage/netsight_storage.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

class NetSightConfiguration extends Equatable {
  /// Default max calls count used in default memory storage.
  static const _defaultMaxCalls = 1000;

  /// Default max logs count.
  static const _defaultMaxLogs = 1000;

  /// External notification adapter to show OS notifications when calls arrive.
  /// If null, OS notifications are disabled.
  final NetSightNotificationAdapter? notificationAdapter;

  /// Whether to display a floating draggable in-app bubble with live call stats.
  /// When enabled, the bubble automatically appears once the first HTTP call is recorded.
  /// Styled with NetSight colors: green for successes, orange for in-flight requests, and red for errors.
  final bool showOverlayBubble;

  /// Should inspector be opened on device shake (works only with physical
  /// with sensors). Default value is true.
  final bool showInspectorOnShake;

  /// Directionality of app. Directionality of the app will be used if set to
  /// null. Default value is null.
  final TextDirection? directionality;

  /// Flag used to show/hide share button
  final bool showShareButton;

  /// Navigator key used to open inspector. Default value is null.
  final GlobalKey<NavigatorState>? navigatorKey;

  /// Storage where calls will be saved. The default storage is memory storage.
  final NetSightStorage netsightStorage;

  /// Logger instance.
  final NetSightLogger netsightLogger;

  /// Whether duplicate requests (same method & endpoint) should be detected.
  final bool detectDuplicates;

  /// Time window to consider requests as duplicates. Default is 500 ms.
  final Duration duplicateDetectionWindow;

  /// Case-insensitive header names whose values will be replaced with [redactionReplacement] at capture time.
  final Set<String> redactedHeaders;

  /// Case-insensitive JSON/Map keys, query parameter keys, and form-data field names
  /// whose values will be replaced with [redactionReplacement] at capture time.
  final Set<String> redactedBodyKeys;

  /// Replacement string used for redacted values. Defaults to `'[REDACTED]'`.
  final String redactionReplacement;

  /// Sections that are discarded at capture time instead of being stored.
  final NetSightVisibilityConfig visibility;

  /// Console printing of completed HTTP calls. Disabled by default.
  final NetSightConsoleLogConfig consoleLogging;

  /// Which presentation the Request and Response tabs open with.
  /// Defaults to [NetSightDetailsView.simple].
  final NetSightDetailsView detailsView;

  NetSightConfiguration({
    this.notificationAdapter,
    this.showOverlayBubble = false,
    this.showInspectorOnShake = true,
    this.directionality,
    this.showShareButton = true,
    this.detectDuplicates = true,
    this.duplicateDetectionWindow = const Duration(milliseconds: 500),
    this.redactedHeaders = const {},
    this.redactedBodyKeys = const {},
    this.redactionReplacement = '[REDACTED]',
    this.visibility = const NetSightVisibilityConfig(),
    this.consoleLogging = const NetSightConsoleLogConfig(),
    this.detailsView = NetSightDetailsView.simple,
    GlobalKey<NavigatorState>? navigatorKey,
    NetSightStorage? storage,
    NetSightLogger? logger,
  }) : netsightStorage =
           storage ?? NetSightMemoryStorage(maxCallsCount: _defaultMaxCalls),
       navigatorKey = navigatorKey ?? GlobalKey<NavigatorState>(),
       netsightLogger = logger ?? NetSightLogger(maximumSize: _defaultMaxLogs);

  NetSightConfiguration copyWith({
    GlobalKey<NavigatorState>? navigatorKey,
    NetSightNotificationAdapter? notificationAdapter,
    bool? showOverlayBubble,
    bool? showInspectorOnShake,
    TextDirection? directionality,
    bool? showShareButton,
    bool? detectDuplicates,
    Duration? duplicateDetectionWindow,
    Set<String>? redactedHeaders,
    Set<String>? redactedBodyKeys,
    String? redactionReplacement,
    NetSightVisibilityConfig? visibility,
    NetSightConsoleLogConfig? consoleLogging,
    NetSightDetailsView? detailsView,
    NetSightStorage? netsightStorage,
    NetSightLogger? netsightLogger,
  }) => NetSightConfiguration(
    notificationAdapter: notificationAdapter ?? this.notificationAdapter,
    showOverlayBubble: showOverlayBubble ?? this.showOverlayBubble,
    showInspectorOnShake: showInspectorOnShake ?? this.showInspectorOnShake,
    directionality: directionality ?? this.directionality,
    showShareButton: showShareButton ?? this.showShareButton,
    detectDuplicates: detectDuplicates ?? this.detectDuplicates,
    duplicateDetectionWindow:
        duplicateDetectionWindow ?? this.duplicateDetectionWindow,
    redactedHeaders: redactedHeaders ?? this.redactedHeaders,
    redactedBodyKeys: redactedBodyKeys ?? this.redactedBodyKeys,
    redactionReplacement: redactionReplacement ?? this.redactionReplacement,
    visibility: visibility ?? this.visibility,
    consoleLogging: consoleLogging ?? this.consoleLogging,
    detailsView: detailsView ?? this.detailsView,
    navigatorKey: navigatorKey ?? this.navigatorKey,
    storage: netsightStorage ?? this.netsightStorage,
    logger: netsightLogger ?? this.netsightLogger,
  );

  @override
  List<Object?> get props => [
    notificationAdapter,
    showOverlayBubble,
    showInspectorOnShake,
    directionality,
    showShareButton,
    detectDuplicates,
    duplicateDetectionWindow,
    redactedHeaders,
    redactedBodyKeys,
    redactionReplacement,
    visibility,
    consoleLogging,
    detailsView,
    navigatorKey,
    netsightStorage,
    netsightLogger,
  ];
}
