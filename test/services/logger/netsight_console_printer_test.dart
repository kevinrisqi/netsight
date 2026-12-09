import 'package:netsight/src/model/netsight_console_log_config.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_error.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/services/logger/netsight_console_printer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late NetSightHttpCall call;

  setUp(() {
    call = NetSightHttpCall(1)
      ..method = 'POST'
      ..uri = 'https://example.com/items'
      ..duration = 123
      ..request = NetSightHttpRequest()
      ..response = NetSightHttpResponse();
    call.request!
      ..headers = {
        'authorization': '[REDACTED]',
        'content-type': 'application/json',
      }
      ..body = {'password': '[REDACTED]'};
    call.response!
      ..status = 201
      ..headers = {'set-cookie': '[REDACTED]'}
      ..body = '{"ok":true}';
  });

  NetSightConsoleLogConfig enabledConfig({
    bool printRequestHeaders = true,
    bool printRequestBody = true,
    bool printResponseHeaders = true,
    bool printResponseBody = true,
    int maxBodyLength = 1000,
  }) => NetSightConsoleLogConfig(
    enabled: true,
    printRequestHeaders: printRequestHeaders,
    printRequestBody: printRequestBody,
    printResponseHeaders: printResponseHeaders,
    printResponseBody: printResponseBody,
    maxBodyLength: maxBodyLength,
  );

  group('NetSightConsolePrinter', () {
    test('formats method, URL, status and duration in a box', () {
      final text = NetSightConsolePrinter.formatCall(call, enabledConfig());

      expect(text, contains('┌────'));
      expect(text, contains('│ NetSight HTTP call'));
      expect(text, contains('POST https://example.com/items'));
      expect(text, contains('Status: 201 | Duration: 123 ms'));
      expect(text, contains('└────'));
    });

    test('prints only the enabled parts and pretty-prints JSON bodies', () {
      final text = NetSightConsolePrinter.formatCall(
        call,
        enabledConfig(printRequestHeaders: false, printResponseHeaders: false),
      );

      expect(text, contains('Request body:'));
      expect(text, contains('"password": "[REDACTED]"'));
      expect(text, contains('Response body:'));
      expect(text, contains('"ok": true'));
      expect(text, isNot(contains('Request headers:')));
      expect(text, isNot(contains('Response headers:')));
      expect(text, contains('[REDACTED]'));
    });

    test('prints headers when enabled', () {
      final text = NetSightConsolePrinter.formatCall(call, enabledConfig());

      expect(text, contains('Request headers:'));
      expect(text, contains('authorization: [REDACTED]'));
      expect(text, contains('Response headers:'));
      expect(text, contains('set-cookie: [REDACTED]'));
    });

    test('truncates long bodies at maxBodyLength', () {
      call.response!.body = 'abcdefghij';
      final text = NetSightConsolePrinter.formatCall(
        call,
        enabledConfig(maxBodyLength: 5),
      );

      expect(text, contains('abcde'));
      expect(text, contains('... [5 chars omitted]'));
      expect(text, isNot(contains('abcdefghij')));
    });

    test('prints errors attached to a completed call', () {
      call.error = NetSightHttpError()..error = 'Connection timed out';
      final text = NetSightConsolePrinter.formatCall(call, enabledConfig());

      expect(text, contains('Error:'));
      expect(text, contains('Connection timed out'));
    });

    test('does not print when console logging is disabled', () {
      final captured = <String>[];
      NetSightConsolePrinter.printCall(
        call,
        const NetSightConsoleLogConfig(),
        output: captured.add,
      );

      expect(captured, isEmpty);
    });

    test('printCall uses debugPrint by default', () {
      final previous = debugPrint;
      final captured = <String?>[];
      debugPrint = (String? message, {int? wrapWidth}) => captured.add(message);
      addTearDown(() => debugPrint = previous);

      NetSightConsolePrinter.printCall(call, enabledConfig());

      expect(captured.length, 1);
      expect(captured.single, contains('NetSight HTTP call'));
    });
  });
}
