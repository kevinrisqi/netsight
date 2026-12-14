import 'package:netsight/netsight.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../mock/netsight_logger_mock.dart';
import '../mock/netsight_storage_mock.dart';
import '../mock/mocked_data.dart';

void main() {
  late NetSightCore netsightCore;
  late NetSightStorage netsightStorage;
  late NetSightLogger netsightLogger;

  setUp(() {
    registerFallbackValue(MockedData.getLoadingHttpCall());
    registerFallbackValue(NetSightHttpError());
    registerFallbackValue(NetSightHttpResponse());
    registerFallbackValue(NetSightLog(message: ""));
    netsightStorage = NetSightStorageMock();
    netsightLogger = NetSightLoggerMock();

    when(() => netsightStorage.maxCallsCount).thenReturn(1000);
    when(() => netsightStorage.callsStream)
        .thenAnswer((_) => const Stream.empty());
    when(() => netsightStorage.getCalls())
        .thenAnswer((_) => <NetSightHttpCall>[]);
    netsightCore = NetSightCore(
      configuration: NetSightConfiguration(
        showInspectorOnShake: false,
        storage: netsightStorage,
        logger: netsightLogger,
      ),
    );
  });

  group("NetSightCore", () {
    test("should use storage to add call", () {
      when(() => netsightStorage.addCall(any())).thenAnswer((_) => () {});

      netsightCore.addCall(MockedData.getLoadingHttpCall());

      verify(() => netsightStorage.addCall(any()));
    });

    test("should use storage to add error", () {
      when(() => netsightStorage.addError(any(), any()))
          .thenAnswer((_) => () {});

      netsightCore.addError(NetSightHttpError(), 0);

      verify(() => netsightStorage.addError(any(), any()));
    });

    test("should use storage to add response", () {
      when(() => netsightStorage.addResponse(any(), any()))
          .thenAnswer((_) => () {});

      netsightCore.addResponse(NetSightHttpResponse(), 0);

      verify(() => netsightStorage.addResponse(any(), any()));
    });

    test("should use storage to remove calls", () {
      when(() => netsightStorage.removeCalls()).thenAnswer((_) => () {});

      netsightCore.removeCalls();

      verify(() => netsightStorage.removeCalls());
    });

    test("should use storage to get calls stream", () async {
      final calls = [MockedData.getLoadingHttpCall()];
      when(() => netsightStorage.callsStream)
          .thenAnswer((_) => Stream.value(calls));

      expect(await netsightCore.callsStream.first, calls);

      verify(() => netsightStorage.callsStream);
    });

    test("should use storage to get calls", () {
      final calls = [MockedData.getLoadingHttpCall()];
      when(() => netsightStorage.getCalls()).thenAnswer((_) => calls);

      expect(netsightCore.getCalls(), calls);

      verify(() => netsightStorage.getCalls());
    });

    test("should use logger to add log", () {
      when(() => netsightLogger.add(any())).thenAnswer((_) => {});

      netsightCore.addLog(NetSightLog(message: "test"));

      verify(() => netsightCore.addLog(any()));
    });

    test("should use logger to add logs", () {
      when(() => netsightLogger.addAll(any())).thenAnswer((_) => {});

      netsightCore.addLogs([NetSightLog(message: "test")]);

      verify(() => netsightCore.addLogs(any()));
    });

    test(
      "should print redacted completed calls when console logging is enabled",
      () {
        final consoleCore = NetSightCore(
          configuration: NetSightConfiguration(
            showInspectorOnShake: false,
            consoleLogging: NetSightConsoleLogConfig(
              enabled: true,
              printRequestHeaders: true,
              printResponseHeaders: true,
              printResponseBody: true,
            ),
            redactedHeaders: {'authorization'},
            redactedBodyKeys: {'token'},
          ),
        );
        final previousDebugPrint = debugPrint;
        final captured = <String?>[];
        debugPrint = (String? message, {int? wrapWidth}) =>
            captured.add(message);
        addTearDown(() {
          debugPrint = previousDebugPrint;
          consoleCore.dispose();
        });

        final call = NetSightHttpCall(99)
          ..method = 'GET'
          ..uri = 'https://example.com/secure?token=secret'
          ..request = NetSightHttpRequest();
        consoleCore.addCall(call);
        consoleCore.addResponse(
          NetSightHttpResponse()
            ..status = 200
            ..headers = {'authorization': 'secret'}
            ..body = {'token': 'secret', 'ok': true}
            ..time = DateTime.now(),
          99,
        );

        expect(captured, hasLength(1));
        expect(captured.single, contains('GET https://example.com/secure'));
        expect(captured.single, contains('Status: 200'));
        expect(captured.single, contains('[REDACTED]'));
        expect(captured.single, isNot(contains('secret')));
      },
    );
  });
}
