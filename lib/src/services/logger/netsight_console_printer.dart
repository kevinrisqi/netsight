import 'dart:convert';

import 'package:netsight/src/model/netsight_console_log_config.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_error.dart';
import 'package:flutter/foundation.dart';

/// Formats completed HTTP calls in a readable box for the debug console.
class NetSightConsolePrinter {
  static const String _divider =
      '┌────────────────────────────────────────────────────────────';
  static const String _separator =
      '├────────────────────────────────────────────────────────────';
  static const String _footer =
      '└────────────────────────────────────────────────────────────';

  /// Prints [call] to the debug console when [config] enables console logging.
  /// An [output] callback can be supplied by callers that want to capture the
  /// exact text instead.
  static void printCall(
    NetSightHttpCall call,
    NetSightConsoleLogConfig config, {
    void Function(String message)? output,
  }) {
    if (!config.enabled) return;

    final message = formatCall(call, config);
    if (output != null) {
      output(message);
    } else {
      debugPrint(message);
    }
  }

  /// Builds the boxed console text for [call].
  static String formatCall(
    NetSightHttpCall call,
    NetSightConsoleLogConfig config,
  ) {
    final buffer = StringBuffer()
      ..writeln(_divider)
      ..writeln('│ NetSight HTTP call')
      ..writeln(_separator)
      ..writeln('│ ${call.method} ${call.uri}')
      ..writeln(
        '│ Status: ${call.response?.status ?? 'unknown'}'
        ' | Duration: ${_duration(call)} ms',
      );

    void writeSection(String title, String content) {
      buffer.writeln('│ $title');
      for (final line in content.split('\n')) {
        buffer.writeln('│   $line');
      }
    }

    if (config.printRequestHeaders) {
      writeSection('Request headers:', _formatHeaders(call.request?.headers));
    }
    if (config.printRequestBody) {
      writeSection(
        'Request body:',
        _formatBody(call.request?.body, config.maxBodyLength),
      );
    }
    if (config.printResponseHeaders) {
      writeSection('Response headers:', _formatHeaders(call.response?.headers));
    }
    if (config.printResponseBody) {
      writeSection(
        'Response body:',
        _formatBody(call.response?.body, config.maxBodyLength),
      );
    }

    final errorText = _formatError(call.error);
    if (errorText != null) {
      writeSection('Error:', errorText);
    }

    buffer.writeln(_footer);
    return buffer.toString();
  }

  static int _duration(NetSightHttpCall call) {
    if (call.duration != 0) return call.duration;
    final requestTime = call.request?.time;
    final responseTime = call.response?.time;
    if (requestTime == null || responseTime == null) return 0;
    return responseTime.millisecondsSinceEpoch -
        requestTime.millisecondsSinceEpoch;
  }

  static String _formatHeaders(Map<String, String>? headers) {
    if (headers == null || headers.isEmpty) return '(empty)';
    return headers.entries
        .map((entry) => '${entry.key}: ${entry.value.replaceAll('\n', ' ')}')
        .join('\n');
  }

  static String _formatBody(dynamic body, int maxBodyLength) {
    if (body == null) return '(empty)';

    var text = _prettyBody(body);
    if (text.isEmpty) return '(empty)';

    if (maxBodyLength > 0 && text.length > maxBodyLength) {
      final hidden = text.length - maxBodyLength;
      text = '${text.substring(0, maxBodyLength)}\n... [$hidden chars omitted]';
    }
    return text;
  }

  static String _prettyBody(dynamic body) {
    if (body is String) {
      final trimmed = body.trim();
      if (trimmed.isEmpty) return '';
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          return const JsonEncoder.withIndent('  ')
              .convert(jsonDecode(trimmed));
        } catch (_) {
          return body;
        }
      }
      return body;
    }

    try {
      return const JsonEncoder.withIndent('  ').convert(body);
    } catch (_) {
      return body.toString();
    }
  }

  static String? _formatError(dynamic error) {
    if (error == null) return null;
    final value = error is NetSightHttpError ? error.error : error;
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
