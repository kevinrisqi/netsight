import 'package:netsight/src/core/netsight_core.dart';

/// Adapter mixin which is used in http client adapters.
mixin NetSightAdapter {
  NetSightCore? _netsightCore;

  /// The injected core. Throws a [StateError] when no core was injected yet;
  /// adapters that must tolerate that should use [netsightCoreOrNull].
  NetSightCore get netsightCore {
    final core = _netsightCore;
    if (core == null) {
      throw StateError(
        'NetSightCore has not been injected. Call NetSight.addAdapter first.',
      );
    }
    return core;
  }

  /// The injected core, or null when none was injected yet.
  NetSightCore? get netsightCoreOrNull => _netsightCore;

  /// Injects [NetSightCore] into adapter. Injecting again replaces the core.
  void injectCore(NetSightCore netsightCore) => _netsightCore = netsightCore;
}
