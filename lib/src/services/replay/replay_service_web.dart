import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/services/replay/replay_service.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/services/replay/replay_snapshot_store.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_general_dialog.dart';
import 'package:flutter/material.dart';

class ReplayServiceImpl implements ReplayService {
  final NetSightCore core;

  ReplayServiceImpl(this.core, {NetSightReplaySnapshotStore? snapshots});

  @override
  Future<void> replayCall({
    required NetSightHttpCall originalCall,
    required BuildContext context,
  }) async {
    NetSightGeneralDialog.show(
      context: context,
      title: context.i18n(TranslationKey.callDetailsError),
      description: context.i18n(TranslationKey.replayNotSupportedOnPlatform),
    );
  }
}
