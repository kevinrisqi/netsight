import 'package:netsight/src/core/netsight_core.dart';

import 'replay_service_stub.dart'
    if (dart.library.io) 'replay_service_io.dart'
    if (dart.library.js_interop) 'replay_service_web.dart';

import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/services/replay/replay_snapshot_store.dart';
import 'package:flutter/material.dart';

abstract class ReplayService {
  factory ReplayService(
    NetSightCore core, {
    NetSightReplaySnapshotStore? snapshots,
  }) => ReplayServiceImpl(core, snapshots: snapshots);

  Future<void> replayCall({
    required NetSightHttpCall originalCall,
    required BuildContext context,
  });
}
