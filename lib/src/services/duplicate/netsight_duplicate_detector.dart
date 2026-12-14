import 'package:netsight/src/model/netsight_http_call.dart';

class NetSightDuplicateDetector {
  static void inspect({
    required NetSightHttpCall newCall,
    required List<NetSightHttpCall> existingCalls,
    required Duration window,
  }) {
    final cutoff = newCall.createdTime.subtract(window);
    final duplicates = existingCalls
        .where(
          (call) =>
              call.id != newCall.id &&
              call.method == newCall.method &&
              call.endpoint == newCall.endpoint &&
              _query(call) == _query(newCall) &&
              call.createdTime.isAfter(cutoff),
        )
        .toList();

    if (duplicates.isNotEmpty) {
      newCall.isDuplicate = true;
      for (final duplicate in duplicates) {
        duplicate.isDuplicate = true;
      }
    }
  }

  /// Canonical query string of [call], so `/items?page=1` and `/items?page=2`
  /// are not treated as duplicates of each other.
  static String _query(NetSightHttpCall call) {
    final parameters = call.request?.queryParameters;
    if (parameters != null && parameters.isNotEmpty) {
      final keys = parameters.keys.toList()..sort();
      return keys.map((key) => '$key=${parameters[key]}').join('&');
    }
    final queryStart = call.uri.indexOf('?');
    if (queryStart == -1) {
      return '';
    }
    final fragmentStart = call.uri.indexOf('#', queryStart);
    return call.uri.substring(
      queryStart + 1,
      fragmentStart == -1 ? call.uri.length : fragmentStart,
    );
  }
}
