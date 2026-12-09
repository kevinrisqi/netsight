import 'package:equatable/equatable.dart';

/// Options that hide entire sections of HTTP calls.
///
/// All flags default to false, which keeps every section visible. Sections
/// hidden here are discarded at capture time and never reach storage, exports,
/// sharing, or the inspector UI.
class NetSightVisibilityConfig extends Equatable {
  const NetSightVisibilityConfig({
    this.hideRequestHeaders = false,
    this.hideRequestQueryParameters = false,
    this.hideRequestCookies = false,
    this.hideRequestFormData = false,
    this.hideRequestBody = false,
    this.hideResponseHeaders = false,
    this.hideResponseBody = false,
    this.hideResponseStatus = false,
    this.hideResponseSize = false,
    this.hideServer = false,
    this.hideClient = false,
    this.hideTag = false,
  });

  final bool hideRequestHeaders;
  final bool hideRequestQueryParameters;
  final bool hideRequestCookies;
  final bool hideRequestFormData;
  final bool hideRequestBody;
  final bool hideResponseHeaders;
  final bool hideResponseBody;
  final bool hideResponseStatus;
  final bool hideResponseSize;
  final bool hideServer;
  final bool hideClient;
  final bool hideTag;

  NetSightVisibilityConfig copyWith({
    bool? hideRequestHeaders,
    bool? hideRequestQueryParameters,
    bool? hideRequestCookies,
    bool? hideRequestFormData,
    bool? hideRequestBody,
    bool? hideResponseHeaders,
    bool? hideResponseBody,
    bool? hideResponseStatus,
    bool? hideResponseSize,
    bool? hideServer,
    bool? hideClient,
    bool? hideTag,
  }) {
    return NetSightVisibilityConfig(
      hideRequestHeaders: hideRequestHeaders ?? this.hideRequestHeaders,
      hideRequestQueryParameters:
          hideRequestQueryParameters ?? this.hideRequestQueryParameters,
      hideRequestCookies: hideRequestCookies ?? this.hideRequestCookies,
      hideRequestFormData: hideRequestFormData ?? this.hideRequestFormData,
      hideRequestBody: hideRequestBody ?? this.hideRequestBody,
      hideResponseHeaders: hideResponseHeaders ?? this.hideResponseHeaders,
      hideResponseBody: hideResponseBody ?? this.hideResponseBody,
      hideResponseStatus: hideResponseStatus ?? this.hideResponseStatus,
      hideResponseSize: hideResponseSize ?? this.hideResponseSize,
      hideServer: hideServer ?? this.hideServer,
      hideClient: hideClient ?? this.hideClient,
      hideTag: hideTag ?? this.hideTag,
    );
  }

  @override
  List<Object?> get props => [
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
  ];
}
