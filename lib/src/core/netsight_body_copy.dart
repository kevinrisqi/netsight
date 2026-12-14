import 'dart:typed_data' show TypedData;

/// Takes a snapshot of a captured body so later mutations done by the host
/// app (or by redaction) cannot leak into what was captured, and vice versa.
///
/// [Map]s and [List]s are copied recursively; every other object (strings,
/// numbers, bytes, streams, ...) is returned as is.
dynamic netSightCopyBody(dynamic body, {int maxDepth = 64}) {
  if (maxDepth <= 0 || body is TypedData) {
    return body;
  }
  if (body is Map) {
    return <dynamic, dynamic>{
      for (final entry in body.entries)
        entry.key: netSightCopyBody(entry.value, maxDepth: maxDepth - 1),
    };
  }
  if (body is List) {
    return <dynamic>[
      for (final item in body) netSightCopyBody(item, maxDepth: maxDepth - 1),
    ];
  }
  return body;
}
