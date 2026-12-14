/// Generates process-unique, strictly increasing ids for captured HTTP calls.
///
/// Based on the microsecond clock so ids keep roughly following time, but
/// forced to be strictly increasing so two calls created within the same
/// microsecond can never share an id.
class NetSightIdGenerator {
  NetSightIdGenerator._();

  static int _last = 0;

  /// Returns a new unique id.
  static int next() {
    var id = DateTime.now().microsecondsSinceEpoch;
    if (id <= _last) {
      id = _last + 1;
    }
    _last = id;
    return id;
  }
}
