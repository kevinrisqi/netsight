/// Helpers for reading captured header maps.
class NetSightHeaders {
  const NetSightHeaders._();

  /// Case-insensitive lookup of header [name] (pass it lower-case).
  ///
  /// Tolerates the older `"[value]"` form (a single surrounding bracket pair)
  /// that response header values used to be stored in. Returns null when the
  /// header is missing.
  static String? value(Map<String, dynamic>? headers, String name) {
    if (headers == null) {
      return null;
    }
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == name) {
        final value = entry.value;
        return value == null ? null : unbracket(value.toString());
      }
    }
    return null;
  }

  /// Strips one surrounding `[` `]` pair, if present.
  static String unbracket(String value) {
    if (value.length >= 2 && value.startsWith('[') && value.endsWith(']')) {
      return value.substring(1, value.length - 1);
    }
    return value;
  }
}
