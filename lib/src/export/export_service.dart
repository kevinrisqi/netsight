// ignore_for_file: use_build_context_synchronously

import 'package:netsight/src/export/exporter.dart';
import 'package:netsight/src/services/permission/permission_service.dart';
import 'package:netsight/src/services/share/share_service.dart';
import 'package:netsight/src/export/text_exporter.dart';
import 'package:netsight/src/services/file_save/file_save_service.dart';
import 'package:netsight/src/model/export_result.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/loading_dialog.dart';
import 'package:netsight/src/utils/curl.dart';
import 'package:netsight/src/utils/utils.dart';
import 'package:material_ui/material_ui.dart';

class ExportService {
  static const String _fileName = "netsight_log";

  static Future<ExportResult> shareCall({
    required BuildContext context,
    required NetSightHttpCall call,
    Rect? sharePositionOrigin,
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) async {
    LoadingDialog.show(context);
    await Future.delayed(Duration.zero);
    try {
      final callLog = await TextExporter().buildFullCallLog(
        call: call,
        context: context,
        visibility: visibility,
      );

      if (callLog == null) {
        return ExportResult(
          success: false,
          error: ExportResultError.logGenerate,
        );
      }

      await ShareService.share(
        context: context,
        text: callLog,
        subject: context.i18n(TranslationKey.emailSubject),
        sharePositionOrigin: sharePositionOrigin,
      );

      return ExportResult(success: true);
    } finally {
      LoadingDialog.hide(context);
    }
  }

  static Future<ExportResult> shareCurlCommand({
    required BuildContext context,
    required NetSightHttpCall call,
    Rect? sharePositionOrigin,
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) async {
    final curl = Curl.getCurlCommand(call, visibility: visibility);
    await ShareService.share(
      context: context,
      text: curl,
      subject: context.i18n(TranslationKey.emailSubject),
      sharePositionOrigin: sharePositionOrigin,
    );

    return ExportResult(success: true);
  }

  /// Format log based on [calls] and saves it to file using [exporter].
  static Future<ExportResult> exportCalls({
    required BuildContext context,
    required List<NetSightHttpCall> calls,
    required Exporter exporter,
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) async {
    if (calls.isEmpty) {
      return ExportResult(success: false, error: ExportResultError.empty);
    }

    final bool permissionStatus = await PermissionService.getPermissionStatus();
    if (!permissionStatus) {
      final bool status = await PermissionService.requestPermission();
      if (!status) {
        return ExportResult(
          success: false,
          error: ExportResultError.permission,
        );
      }
    }

    LoadingDialog.show(context);
    await Future.delayed(Duration.zero);
    try {
      final String content;
      try {
        content = await exporter.generate(
          context: context,
          calls: calls,
          visibility: visibility,
        );
      } catch (exception) {
        NetSightUtils.log("Failed to generate export: $exception");
        return ExportResult(
          success: false,
          error: ExportResultError.logGenerate,
        );
      }
      final String fileName =
          '${_fileName}_${DateTime.now().millisecondsSinceEpoch}.${exporter.fileExtension}';

      return await FileSaveService.saveContentToFile(
        fileName: fileName,
        content: content,
      );
    } finally {
      LoadingDialog.hide(context);
    }
  }
}
