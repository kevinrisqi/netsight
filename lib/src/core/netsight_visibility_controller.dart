import 'package:flutter/foundation.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';

/// Sections that can be hidden in call details at runtime.
enum NetSightVisibilitySection {
  hideRequestHeaders,
  hideRequestQueryParameters,
  hideRequestCookies,
  hideRequestFormData,
  hideRequestBody,
  hideResponseHeaders,
  hideResponseBody,
  hideResponseStatus,
  hideResponseSize,
  hideServer,
  hideClient,
  hideTag,
}

/// Runtime visibility state for the inspector. Sections hidden at capture time
/// are locked and cannot be shown again from the Settings page.
class NetSightVisibilityController
    extends ValueNotifier<NetSightVisibilityConfig> {
  NetSightVisibilityController(super.initial) : _configured = initial;

  final NetSightVisibilityConfig _configured;

  bool isHidden(NetSightVisibilitySection section) => _valueOf(value, section);

  bool isLocked(NetSightVisibilitySection section) =>
      _valueOf(_configured, section);

  /// Visibility flags from both capture-time configuration and runtime toggles.
  NetSightVisibilityConfig get effective {
    final current = value;
    return current.copyWith(
      hideRequestHeaders:
          _configured.hideRequestHeaders || current.hideRequestHeaders,
      hideRequestQueryParameters:
          _configured.hideRequestQueryParameters ||
          current.hideRequestQueryParameters,
      hideRequestCookies:
          _configured.hideRequestCookies || current.hideRequestCookies,
      hideRequestFormData:
          _configured.hideRequestFormData || current.hideRequestFormData,
      hideRequestBody: _configured.hideRequestBody || current.hideRequestBody,
      hideResponseHeaders:
          _configured.hideResponseHeaders || current.hideResponseHeaders,
      hideResponseBody:
          _configured.hideResponseBody || current.hideResponseBody,
      hideResponseStatus:
          _configured.hideResponseStatus || current.hideResponseStatus,
      hideResponseSize:
          _configured.hideResponseSize || current.hideResponseSize,
      hideServer: _configured.hideServer || current.hideServer,
      hideClient: _configured.hideClient || current.hideClient,
      hideTag: _configured.hideTag || current.hideTag,
    );
  }

  void setHidden(NetSightVisibilitySection section, bool hidden) {
    if (isLocked(section)) {
      return;
    }
    value = _copyWith(value, section, hidden);
  }

  bool _valueOf(
    NetSightVisibilityConfig config,
    NetSightVisibilitySection section,
  ) {
    return switch (section) {
      NetSightVisibilitySection.hideRequestHeaders => config.hideRequestHeaders,
      NetSightVisibilitySection.hideRequestQueryParameters =>
        config.hideRequestQueryParameters,
      NetSightVisibilitySection.hideRequestCookies => config.hideRequestCookies,
      NetSightVisibilitySection.hideRequestFormData =>
        config.hideRequestFormData,
      NetSightVisibilitySection.hideRequestBody => config.hideRequestBody,
      NetSightVisibilitySection.hideResponseHeaders =>
        config.hideResponseHeaders,
      NetSightVisibilitySection.hideResponseBody => config.hideResponseBody,
      NetSightVisibilitySection.hideResponseStatus => config.hideResponseStatus,
      NetSightVisibilitySection.hideResponseSize => config.hideResponseSize,
      NetSightVisibilitySection.hideServer => config.hideServer,
      NetSightVisibilitySection.hideClient => config.hideClient,
      NetSightVisibilitySection.hideTag => config.hideTag,
    };
  }

  NetSightVisibilityConfig _copyWith(
    NetSightVisibilityConfig config,
    NetSightVisibilitySection section,
    bool hidden,
  ) {
    return switch (section) {
      NetSightVisibilitySection.hideRequestHeaders => config.copyWith(
        hideRequestHeaders: hidden,
      ),
      NetSightVisibilitySection.hideRequestQueryParameters => config.copyWith(
        hideRequestQueryParameters: hidden,
      ),
      NetSightVisibilitySection.hideRequestCookies => config.copyWith(
        hideRequestCookies: hidden,
      ),
      NetSightVisibilitySection.hideRequestFormData => config.copyWith(
        hideRequestFormData: hidden,
      ),
      NetSightVisibilitySection.hideRequestBody => config.copyWith(
        hideRequestBody: hidden,
      ),
      NetSightVisibilitySection.hideResponseHeaders => config.copyWith(
        hideResponseHeaders: hidden,
      ),
      NetSightVisibilitySection.hideResponseBody => config.copyWith(
        hideResponseBody: hidden,
      ),
      NetSightVisibilitySection.hideResponseStatus => config.copyWith(
        hideResponseStatus: hidden,
      ),
      NetSightVisibilitySection.hideResponseSize => config.copyWith(
        hideResponseSize: hidden,
      ),
      NetSightVisibilitySection.hideServer => config.copyWith(
        hideServer: hidden,
      ),
      NetSightVisibilitySection.hideClient => config.copyWith(
        hideClient: hidden,
      ),
      NetSightVisibilitySection.hideTag => config.copyWith(hideTag: hidden),
    };
  }
}
