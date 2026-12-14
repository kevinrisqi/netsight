import 'package:netsight/src/core/netsight_body_copy.dart';
import 'package:netsight/src/model/netsight_http_call.dart';

/// Raw request data captured before redaction and visibility rules are
/// applied. It only exists so a call can be replayed faithfully; it is kept in
/// memory only and must never be shown in the UI or exported.
class NetSightReplaySnapshot {
  const NetSightReplaySnapshot({
    required this.method,
    required this.uri,
    required this.headers,
    required this.contentType,
    required this.body,
    required this.isFormData,
  });

  final String method;
  final String uri;
  final Map<String, String> headers;
  final String? contentType;
  final dynamic body;

  /// Whether the original request was multipart / form data (fields or files).
  final bool isFormData;
}

/// Bounded in-memory store of [NetSightReplaySnapshot]s keyed by call id.
class NetSightReplaySnapshotStore {
  final Map<int, NetSightReplaySnapshot> _snapshots =
      <int, NetSightReplaySnapshot>{};

  /// Number of snapshots currently held.
  int get length => _snapshots.length;

  /// Captures the raw request of [call]. The oldest snapshots are evicted so
  /// that at most [maxCalls] are kept, mirroring the call storage limit.
  void capture(NetSightHttpCall call, {required int maxCalls}) {
    final request = call.request;
    final snapshot = NetSightReplaySnapshot(
      method: call.method,
      uri: call.uri,
      headers: Map<String, String>.of(request?.headers ?? const {}),
      contentType: request?.contentType,
      body: netSightCopyBody(request?.body),
      isFormData:
          (request?.formDataFields?.isNotEmpty ?? false) ||
          (request?.formDataFiles?.isNotEmpty ?? false),
    );

    _snapshots.remove(call.id);
    _snapshots[call.id] = snapshot;

    final limit = maxCalls > 0 ? maxCalls : 1;
    while (_snapshots.length > limit) {
      _snapshots.remove(_snapshots.keys.first);
    }
  }

  /// Returns the raw snapshot for [callId], if still available.
  NetSightReplaySnapshot? get(int callId) => _snapshots[callId];

  /// Drops every snapshot.
  void clear() => _snapshots.clear();
}
