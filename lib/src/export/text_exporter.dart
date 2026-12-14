// ignore_for_file: use_build_context_synchronously

import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:netsight/src/utils/utils.dart';
import 'package:netsight/src/utils/conversion_utils.dart';
import 'package:netsight/src/export/exporter.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/utils/netsight_call_scrubber.dart';
import 'package:netsight/src/utils/netsight_parser.dart';
import 'package:netsight/src/utils/curl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/src/services/package_info/package_info_service.dart';

class TextExporter implements Exporter {
  /// Histories with at least [isolateThreshold] calls are generated in a
  /// background isolate (when their data is sendable); smaller ones are
  /// generated in place, yielding to the event loop between batches.
  TextExporter({this.isolateThreshold = 25});

  final int isolateThreshold;

  @override
  String get fileExtension => 'txt';

  @override
  Future<String> generate({
    required BuildContext? context,
    required List<NetSightHttpCall> calls,
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) async {
    final StringBuffer stringBuffer = StringBuffer();
    if (context != null) {
      stringBuffer.write(await _buildNetSightLog(context: context));
    }

    final job = _TextJob(
      calls,
      visibility,
      context == null ? null : _labelsFor(context),
    );

    if (calls.length >= isolateThreshold) {
      try {
        stringBuffer.write(await compute(_buildCallLogs, job));
        return stringBuffer.toString();
      } catch (_) {
        // Call data that cannot be sent to another isolate: build it here.
      }
    }

    for (var i = 0; i < calls.length; i++) {
      stringBuffer.write(_buildCallLog(calls[i], job.labels, visibility));
      if (i % 20 == 19) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    return stringBuffer.toString();
  }

  /// Builds log string based on data collected from package info.
  Future<String> _buildNetSightLog({required BuildContext context}) async {
    final packageInfo = await PackageInfoService.getPackageInfo();

    return '${context.i18n(TranslationKey.saveHeaderTitle)}\n'
        '${context.i18n(TranslationKey.saveHeaderAppName)}  ${packageInfo.appName}\n'
        '${context.i18n(TranslationKey.saveHeaderPackage)} ${packageInfo.packageName}\n'
        '${context.i18n(TranslationKey.saveHeaderVersion)} ${packageInfo.version}\n'
        '${context.i18n(TranslationKey.saveHeaderBuildNumber)} ${packageInfo.buildNumber}\n'
        '${context.i18n(TranslationKey.saveHeaderGenerated)} ${DateTime.now().toIso8601String()}\n'
        '\n';
  }

  /// Builds full call log string (package info log and call log).
  Future<String?> buildFullCallLog({
    required BuildContext context,
    required NetSightHttpCall call,
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) async {
    try {
      return await _buildNetSightLog(context: context) +
          _buildCallLog(call, _labelsFor(context), visibility);
    } catch (exception) {
      NetSightUtils.log("Failed to generate call log: $exception");
      return null;
    }
  }

  static Map<TranslationKey, String> _labelsFor(BuildContext context) => {
    for (final key in _labelKeys) key: context.i18n(key),
  };
}

/// Translation keys used by the call log, resolved up front so the log can be
/// built without a [BuildContext] (e.g. in a background isolate).
const List<TranslationKey> _labelKeys = [
  TranslationKey.callRequestBodyEmpty,
  TranslationKey.parserFailed,
  TranslationKey.saveLogId,
  TranslationKey.saveLogGeneralData,
  TranslationKey.saveLogServer,
  TranslationKey.saveLogMethod,
  TranslationKey.saveLogEndpoint,
  TranslationKey.saveLogClient,
  TranslationKey.saveLogDuration,
  TranslationKey.saveLogSecured,
  TranslationKey.saveLogCompleted,
  TranslationKey.saveLogRequest,
  TranslationKey.saveLogRequestTime,
  TranslationKey.saveLogRequestContentType,
  TranslationKey.saveLogRequestCookies,
  TranslationKey.saveLogRequestHeaders,
  TranslationKey.saveLogRequestQueryParams,
  TranslationKey.saveLogRequestSize,
  TranslationKey.saveLogRequestBody,
  TranslationKey.saveLogResponse,
  TranslationKey.saveLogResponseTime,
  TranslationKey.saveLogResponseStatus,
  TranslationKey.saveLogResponseSize,
  TranslationKey.saveLogResponseHeaders,
  TranslationKey.saveLogResponseBody,
  TranslationKey.saveLogError,
  TranslationKey.saveLogStackTrace,
  TranslationKey.saveLogCurl,
];

class _TextJob {
  const _TextJob(this.calls, this.visibility, this.labels);

  final List<NetSightHttpCall> calls;
  final NetSightVisibilityConfig visibility;
  final Map<TranslationKey, String>? labels;
}

String _buildCallLogs(_TextJob job) {
  final StringBuffer buffer = StringBuffer();
  for (final call in job.calls) {
    buffer.write(_buildCallLog(call, job.labels, job.visibility));
  }
  return buffer.toString();
}

Object? _toEncodable(Object? value) => value.toString();

final JsonEncoder _encoder = JsonEncoder.withIndent('  ', _toEncodable);

/// JSON text of [value]; null (e.g. missing response headers) is empty.
String _json(Object? value) => value == null ? '' : _encoder.convert(value);

/// Build log string based on [call]. Without [labels] (no context) only
/// minimal information is written.
String _buildCallLog(
  NetSightHttpCall call,
  Map<TranslationKey, String>? labels,
  NetSightVisibilityConfig visibility,
) {
  final StringBuffer stringBuffer = StringBuffer();

  if (labels == null) {
    // Fallback if context is null (minimal info)
    stringBuffer.writeAll([
      'ID: ${call.id}\n',
      if (!visibility.hideServer) 'Server: ${call.server}\n',
      'Method: ${call.method}\n',
      'Endpoint: ${_endpoint(call, visibility)}\n',
      'Duration: ${ConversionUtils.formatTime(call.duration)}\n',
      '\n',
    ]);
    return stringBuffer.toString();
  }

  String t(TranslationKey key) => labels[key] ?? key.toString();

  final request = NetSightCallScrubber.scrubRequest(call.request, visibility);
  final response = NetSightCallScrubber.scrubResponse(
    call.response,
    visibility,
  );

  String body(dynamic value) => NetSightParser.formatBodyWith(
    body: value,
    emptyText: t(TranslationKey.callRequestBodyEmpty),
    failedText: t(TranslationKey.parserFailed),
  );

  stringBuffer.writeAll([
    '===========================================\n',
    '${t(TranslationKey.saveLogId)} ${call.id}\n',
    '============================================\n',
    '--------------------------------------------\n',
    '${t(TranslationKey.saveLogGeneralData)}\n',
    '--------------------------------------------\n',
    if (!visibility.hideServer)
      '${t(TranslationKey.saveLogServer)} ${call.server} \n',
    '${t(TranslationKey.saveLogMethod)} ${call.method} \n',
    '${t(TranslationKey.saveLogEndpoint)} ${_endpoint(call, visibility)} \n',
    if (!visibility.hideClient)
      '${t(TranslationKey.saveLogClient)} ${call.client} \n',
    '${t(TranslationKey.saveLogDuration)} ${ConversionUtils.formatTime(call.duration)}\n',
    '${t(TranslationKey.saveLogSecured)} ${call.secure}\n',
    '${t(TranslationKey.saveLogCompleted)}: ${!call.loading} \n',
    '--------------------------------------------\n',
    '${t(TranslationKey.saveLogRequest)}\n',
    '--------------------------------------------\n',
    '${t(TranslationKey.saveLogRequestTime)} ${request?.time}\n',
    if (!visibility.hideRequestHeaders)
      '${t(TranslationKey.saveLogRequestContentType)}: ${request?.contentType}\n',
    if (!visibility.hideRequestCookies)
      '${t(TranslationKey.saveLogRequestCookies)} ${_json(request?.cookies ?? [])}\n',
    if (!visibility.hideRequestHeaders)
      '${t(TranslationKey.saveLogRequestHeaders)} ${_json(request?.headers)}\n',
    if (request?.queryParameters.isNotEmpty ?? false)
      '${t(TranslationKey.saveLogRequestQueryParams)} ${_json(request?.queryParameters)}\n',
    '${t(TranslationKey.saveLogRequestSize)} ${ConversionUtils.formatBytes(request?.size ?? 0)}\n',
    if (!visibility.hideRequestBody)
      '${t(TranslationKey.saveLogRequestBody)} ${body(request?.body)}\n',
    '--------------------------------------------\n',
    '${t(TranslationKey.saveLogResponse)}\n',
    '--------------------------------------------\n',
    '${t(TranslationKey.saveLogResponseTime)} ${response?.time}\n',
    if (!visibility.hideResponseStatus)
      '${t(TranslationKey.saveLogResponseStatus)} ${response?.status}\n',
    if (!visibility.hideResponseSize)
      '${t(TranslationKey.saveLogResponseSize)} ${ConversionUtils.formatBytes(response?.size ?? 0)}\n',
    if (!visibility.hideResponseHeaders)
      '${t(TranslationKey.saveLogResponseHeaders)} ${_json(response?.headers)}\n',
    if (!visibility.hideResponseBody)
      '${t(TranslationKey.saveLogResponseBody)} ${body(response?.body)}\n',
  ]);

  if (call.error != null) {
    stringBuffer.writeAll([
      '--------------------------------------------\n',
      '${t(TranslationKey.saveLogError)}\n',
      '--------------------------------------------\n',
      '${t(TranslationKey.saveLogError)}: ${call.error?.error}\n',
    ]);

    if (call.error?.stackTrace != null) {
      stringBuffer.write(
        '${t(TranslationKey.saveLogStackTrace)}: ${call.error?.stackTrace}\n',
      );
    }
  }

  stringBuffer.writeAll([
    '--------------------------------------------\n',
    '${t(TranslationKey.saveLogCurl)}\n',
    '--------------------------------------------\n',
    Curl.getCurlCommand(call, visibility: visibility),
    '\n',
    '==============================================\n',
    '\n',
  ]);

  return stringBuffer.toString();
}

String _endpoint(NetSightHttpCall call, NetSightVisibilityConfig visibility) =>
    visibility.hideRequestQueryParameters
    ? NetSightCallScrubber.withoutQuery(call.endpoint)
    : call.endpoint;
