import 'dart:async' show TimeoutException;
import 'dart:convert' show jsonEncode, utf8;
import 'dart:io' show HttpClient, HttpClientRequest, HttpClientResponse;

import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/services/replay/replay_body_encoder.dart';
import 'package:netsight/src/services/replay/replay_service.dart';
import 'package:netsight/src/services/replay/replay_snapshot_store.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_error.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/core/netsight_id_generator.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_general_dialog.dart';
import 'package:flutter/material.dart';

class ReplayServiceImpl implements ReplayService {
  final NetSightCore core;
  final NetSightReplaySnapshotStore? snapshots;

  /// Upper bound for a whole replay (connect, send and read the response).
  static const Duration replayTimeout = Duration(seconds: 30);

  ReplayServiceImpl(this.core, {this.snapshots});

  @override
  Future<void> replayCall({
    required NetSightHttpCall originalCall,
    required BuildContext context,
  }) async {
    final NetSightHttpRequest? originalRequest = originalCall.request;
    final NetSightReplaySnapshot? snapshot = snapshots?.get(originalCall.id);

    if (snapshot?.isFormData ??
        (originalRequest?.formDataFields?.isNotEmpty == true ||
            originalRequest?.formDataFiles?.isNotEmpty == true)) {
      _showError(context, TranslationKey.replayMultipartNotSupported);
      return;
    }

    // The stored call is already redacted/hidden, so it is only usable when
    // no raw snapshot is available and nothing was masked in it.
    final NetSightReplaySnapshot source =
        snapshot ?? _snapshotFromStoredCall(originalCall);
    if (snapshot == null && !_isStoredCallReplayable(originalCall, source)) {
      _showError(context, TranslationKey.replayDataUnavailable);
      return;
    }

    final String method = source.method;
    final int newId = NetSightIdGenerator.next();
    final NetSightHttpCall newCall = NetSightHttpCall(newId)
      ..client = originalCall.client
      ..method = originalCall.method
      ..endpoint = originalCall.endpoint
      ..server = originalCall.server
      ..uri = source.uri
      ..secure = originalCall.secure
      ..tag = originalCall.tag
      ..isReplay = true;

    final List<int>? bodyBytes = NetSightReplayBodyEncoder.encode(
      source.body,
      contentType: source.contentType,
    );
    final Map<String, String> headers = Map<String, String>.from(
      source.headers,
    );
    if (bodyBytes != null &&
        NetSightReplayBodyEncoder.isJson(source.body, source.contentType) &&
        !headers.keys.any((key) => key.toLowerCase() == 'content-type')) {
      headers['content-type'] = 'application/json; charset=utf-8';
    }

    final NetSightHttpRequest newRequest = NetSightHttpRequest()
      ..time = DateTime.now()
      ..contentType = source.contentType
      ..headers = headers
      ..queryParameters = Map<String, dynamic>.from(
        originalRequest?.queryParameters ?? {},
      )
      ..body = source.body
      ..size = bodyBytes?.length ?? 0;

    newCall.request = newRequest;
    await core.addCall(newCall);

    final Stopwatch stopwatch = Stopwatch()..start();

    final HttpClient httpClient = HttpClient();
    try {
      final NetSightHttpResponse netsightResponse =
          await _send(
            httpClient: httpClient,
            method: method,
            uri: Uri.parse(source.uri),
            headers: headers,
            bodyBytes: bodyBytes,
            stopwatch: stopwatch,
          ).timeout(
            replayTimeout,
            onTimeout: () => throw TimeoutException(
              'Replay timed out after ${replayTimeout.inSeconds}s',
              replayTimeout,
            ),
          );

      newCall.duration = stopwatch.elapsedMilliseconds;
      newCall.loading = false;
      await core.addResponse(netsightResponse, newId);

      if (context.mounted) {
        NetSightGeneralDialog.show(
          context: context,
          title: context.i18n(TranslationKey.replaySuccess),
          description: context.i18n(TranslationKey.replaySuccessMessage),
        );
      }
    } catch (error, stackTrace) {
      stopwatch.stop();
      newCall.duration = stopwatch.elapsedMilliseconds;
      newCall.loading = false;

      final NetSightHttpError netsightError = NetSightHttpError()
        ..error = error
        ..stackTrace = stackTrace;

      await core.addError(netsightError, newId);

      if (context.mounted) {
        NetSightGeneralDialog.show(
          context: context,
          title: context.i18n(TranslationKey.callDetailsError),
          description: '${context.i18n(TranslationKey.replayError)}: $error',
        );
      }
    } finally {
      httpClient.close(force: true);
    }
  }

  Future<NetSightHttpResponse> _send({
    required HttpClient httpClient,
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    required List<int>? bodyBytes,
    required Stopwatch stopwatch,
  }) async {
    final HttpClientRequest request = await httpClient.openUrl(method, uri);

    headers.forEach((key, value) {
      if (key.toLowerCase() != 'content-length') {
        request.headers.set(key, value);
      }
    });

    if (bodyBytes != null &&
        const ['POST', 'PUT', 'PATCH', 'DELETE'].contains(
          method.toUpperCase(),
        )) {
      request.add(bodyBytes);
    }

    final HttpClientResponse response = await request.close();
    stopwatch.stop();

    final List<int> responseBytes = await response.fold<List<int>>(
      [],
      (buffer, chunk) => buffer..addAll(chunk),
    );
    String responseBody = '';
    try {
      responseBody = utf8.decode(responseBytes);
    } catch (_) {
      responseBody = responseBytes.toString();
    }

    final Map<String, String> responseHeaders = {};
    response.headers.forEach((name, values) {
      responseHeaders[name] = values.join(', ');
    });

    return NetSightHttpResponse()
      ..status = response.statusCode
      ..time = DateTime.now()
      ..size = responseBytes.length
      ..headers = responseHeaders
      ..body = responseBody;
  }

  NetSightReplaySnapshot _snapshotFromStoredCall(NetSightHttpCall call) {
    final NetSightHttpRequest? request = call.request;
    return NetSightReplaySnapshot(
      method: call.method,
      uri: call.uri,
      headers: Map<String, String>.from(request?.headers ?? {}),
      contentType: request?.contentType,
      body: request?.body,
      isFormData: false,
    );
  }

  /// A stored call can only be replayed when its server/uri is still known and
  /// it carries no redaction placeholder.
  bool _isStoredCallReplayable(
    NetSightHttpCall call,
    NetSightReplaySnapshot stored,
  ) {
    final Uri? uri = Uri.tryParse(stored.uri);
    if (stored.uri.isEmpty || uri == null || !uri.hasAuthority) {
      return false;
    }

    final String replacement = core.configuration.redactionReplacement;
    final bool redactionConfigured =
        core.configuration.redactedHeaders.isNotEmpty ||
        core.configuration.redactedBodyKeys.isNotEmpty;
    if (!redactionConfigured || replacement.isEmpty) {
      return true;
    }

    final Set<String> placeholders = {
      replacement,
      Uri.encodeQueryComponent(replacement),
      Uri.encodeComponent(replacement),
    };
    bool containsPlaceholder(String text) =>
        placeholders.any((placeholder) => text.contains(placeholder));

    if (containsPlaceholder(stored.uri) ||
        stored.headers.values.any(containsPlaceholder)) {
      return false;
    }
    final dynamic body = stored.body;
    if (body == null || body is List<int>) {
      return true;
    }
    String bodyText;
    try {
      bodyText = body is String
          ? body
          : jsonEncode(body, toEncodable: (o) => o.toString());
    } catch (_) {
      bodyText = body.toString();
    }
    return !containsPlaceholder(bodyText);
  }

  void _showError(BuildContext context, TranslationKey description) {
    NetSightGeneralDialog.show(
      context: context,
      title: context.i18n(TranslationKey.callDetailsError),
      description: context.i18n(description),
    );
  }
}
