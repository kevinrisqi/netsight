/// Controls printing of completed HTTP calls to the debug console.
class NetSightConsoleLogConfig {
  const NetSightConsoleLogConfig({
    this.enabled = false,
    this.printRequestHeaders = false,
    this.printRequestBody = false,
    this.printResponseHeaders = false,
    this.printResponseBody = false,
    this.maxBodyLength = 1000,
  });

  /// Whether completed calls are printed at all. Disabled by default.
  final bool enabled;

  /// Prints redacted request headers.
  final bool printRequestHeaders;

  /// Prints redacted request body.
  final bool printRequestBody;

  /// Prints redacted response headers.
  final bool printResponseHeaders;

  /// Prints redacted response body.
  final bool printResponseBody;

  /// Maximum number of body characters printed. Values <= 0 print the whole
  /// body.
  final int maxBodyLength;

  NetSightConsoleLogConfig copyWith({
    bool? enabled,
    bool? printRequestHeaders,
    bool? printRequestBody,
    bool? printResponseHeaders,
    bool? printResponseBody,
    int? maxBodyLength,
  }) => NetSightConsoleLogConfig(
    enabled: enabled ?? this.enabled,
    printRequestHeaders: printRequestHeaders ?? this.printRequestHeaders,
    printRequestBody: printRequestBody ?? this.printRequestBody,
    printResponseHeaders: printResponseHeaders ?? this.printResponseHeaders,
    printResponseBody: printResponseBody ?? this.printResponseBody,
    maxBodyLength: maxBodyLength ?? this.maxBodyLength,
  );
}
