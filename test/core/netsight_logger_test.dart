import 'package:netsight/src/services/logger/netsight_logger.dart';
import 'package:netsight/src/model/netsight_log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late NetSightLogger netsightLogger;
  setUp(() {
    netsightLogger = NetSightLogger(maximumSize: 1000);
  });

  group("NetSightLogger", () {
    test("should add log", () {
      final log = NetSightLog(message: "test");

      netsightLogger.add(log);

      expect(netsightLogger.logs, [log]);
    });

    test("should add logs", () {
      final logs = [
        NetSightLog(message: "test"),
        NetSightLog(message: "test2"),
      ];

      netsightLogger.addAll(logs);

      expect(netsightLogger.logs, logs);
    });

    test("should clear logs", () {
      final logs = [
        NetSightLog(message: "test"),
        NetSightLog(message: "test2"),
      ];

      netsightLogger.addAll(logs);

      expect(netsightLogger.logs.isNotEmpty, true);

      netsightLogger.clearLogs();

      expect(netsightLogger.logs.isEmpty, true);
    });

    test("should insert logs in timestamp order", () {
      final base = DateTime(2026, 1, 1, 12);
      final first = NetSightLog(message: 'first', timestamp: base);
      final last = NetSightLog(
        message: 'last',
        timestamp: base.add(const Duration(seconds: 2)),
      );
      final middle = NetSightLog(
        message: 'middle',
        timestamp: base.add(const Duration(seconds: 1)),
      );

      netsightLogger
        ..add(first)
        ..add(last)
        ..add(middle);

      expect(netsightLogger.logs.map((log) => log.message).toList(), [
        'first',
        'middle',
        'last',
      ]);

      final earlier = NetSightLog(
        message: 'earlier',
        timestamp: base.subtract(const Duration(seconds: 1)),
      );
      netsightLogger.add(earlier);
      expect(netsightLogger.logs.first.message, 'earlier');
    });

    test("should append a newer log without disturbing existing order", () {
      final base = DateTime(2026, 1, 1, 12);
      final logs = [
        NetSightLog(message: 'a', timestamp: base),
        NetSightLog(
          message: 'b',
          timestamp: base.add(const Duration(seconds: 1)),
        ),
      ];
      netsightLogger.addAll(logs);
      final before = netsightLogger.logs;

      final newer = NetSightLog(
        message: 'c',
        timestamp: base.add(const Duration(seconds: 3)),
      );
      netsightLogger.add(newer);

      expect(netsightLogger.logs.map((e) => e.message).toList(), [
        'a',
        'b',
        'c',
      ]);
      expect(netsightLogger.logs, isNot(same(before)));
    });

    test("should rotate oldest logs when maximumSize is reached", () {
      final logger = NetSightLogger(maximumSize: 3);
      final base = DateTime(2026, 1, 1, 12);
      for (var i = 0; i < 4; i++) {
        logger.add(
          NetSightLog(
            message: 'log-$i',
            timestamp: base.add(Duration(seconds: i)),
          ),
        );
      }

      expect(logger.logs.length, 3);
      expect(logger.logs.map((e) => e.message).toList(), [
        'log-1',
        'log-2',
        'log-3',
      ]);
    });

    test("should not rotate when maximumSize is zero", () {
      final logger = NetSightLogger(maximumSize: 0);
      logger.addAll([
        NetSightLog(message: 'a', timestamp: DateTime(2026, 1, 1)),
        NetSightLog(message: 'b', timestamp: DateTime(2026, 1, 2)),
      ]);

      expect(logger.logs.length, 2);
    });

    test(
      "should emit a new unmodifiable list instance on every change",
      () async {
        final emissions = <List<NetSightLog>>[];
        final subscription = netsightLogger.logsStream.listen(emissions.add);

        netsightLogger.i('one');
        netsightLogger.w('two');
        await Future<void>.delayed(Duration.zero);
        await subscription.cancel();

        expect(emissions.length, 3);
        expect(emissions[0], isEmpty);
        expect(emissions[1], isNot(same(emissions[2])));
        expect(
          () => emissions.last.add(NetSightLog(message: 'nope')),
          throwsA(isA<UnsupportedError>()),
        );
        expect(
          () => netsightLogger.logs.clear(),
          throwsA(isA<UnsupportedError>()),
        );
      },
    );

    test("should map helpers to diagnostic levels and keep tag metadata", () {
      netsightLogger
        ..d('debug message', tag: 'network')
        ..i('info message')
        ..w('warning message', error: 'slow')
        ..e(
          'error message',
          tag: 'dio',
          error: 'boom',
          stackTrace: StackTrace.current,
        );

      expect(netsightLogger.logs.map((log) => log.level).toList(), [
        DiagnosticLevel.debug,
        DiagnosticLevel.info,
        DiagnosticLevel.warning,
        DiagnosticLevel.error,
      ]);
      expect(netsightLogger.logs.first.tag, 'network');
      expect(netsightLogger.logs.last.tag, 'dio');
      expect(netsightLogger.logs.last.error, 'boom');
      expect(netsightLogger.logs.last.stackTrace, isNotNull);
    });

    test(
      "should return empty android raw logs on non-android platforms",
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        final logs = await netsightLogger.getAndroidRawLogs();
        expect(logs, '');
        debugDefaultTargetPlatformOverride = null;
      },
    );

    test("clearAndroidRawLogs should complete without throwing on non-android platforms", () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(netsightLogger.clearAndroidRawLogs(), completes);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
