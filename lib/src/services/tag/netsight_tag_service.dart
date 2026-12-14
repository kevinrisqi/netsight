class NetSightTagService {
  String? _activeTag;
  int? _remaining;

  /// Tags the next [maxCalls] calls (all calls when null). A [maxCalls] of
  /// zero or less means "tag no calls" and leaves the current state unchanged.
  void tag({required String tag, int? maxCalls}) {
    if (maxCalls != null && maxCalls <= 0) {
      return;
    }
    _activeTag = tag;
    _remaining = maxCalls;
  }

  void clearTag() {
    _activeTag = null;
    _remaining = null;
  }

  String? consumeTag() {
    final currentTag = _activeTag;
    if (_remaining != null) {
      _remaining = _remaining! - 1;
      if (_remaining! <= 0) {
        clearTag();
      }
    }
    return currentTag;
  }
}
