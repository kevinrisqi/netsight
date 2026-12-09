import 'package:netsight/src/services/logcat/logcat_service.dart';

import 'package:netsight/src/utils/operating_system.dart';
import 'package:netsight/src/model/netsight_log.dart';
import 'package:flutter/foundation.dart';
import 'package:rxdart/rxdart.dart';

/// Logger used to handle logs from application.
class NetSightLogger {
  /// Maximum logs size. If 0, logs will be not rotated.
  final int maximumSize;

  /// Subject which keeps logs.
  final BehaviorSubject<List<NetSightLog>> _logsSubject;

  NetSightLogger({required this.maximumSize})
    : _logsSubject = BehaviorSubject.seeded(
        List<NetSightLog>.unmodifiable(<NetSightLog>[]),
      );

  /// Getter of stream of logs
  Stream<List<NetSightLog>> get logsStream => _logsSubject.stream;

  /// Getter of all logs
  List<NetSightLog> get logs => _logsSubject.value;

  /// Adds all logs.
  void addAll(Iterable<NetSightLog> logs) {
    for (var log in logs) {
      add(log);
    }
  }

  /// Adds a debug level log.
  void d(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) => add(
    NetSightLog(
      message: message,
      level: DiagnosticLevel.debug,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
    ),
  );

  /// Adds an info level log.
  void i(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) => add(
    NetSightLog(
      message: message,
      level: DiagnosticLevel.info,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
    ),
  );

  /// Adds a warning level log.
  void w(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) => add(
    NetSightLog(
      message: message,
      level: DiagnosticLevel.warning,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
    ),
  );

  /// Adds an error level log.
  void e(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) => add(
    NetSightLog(
      message: message,
      level: DiagnosticLevel.error,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
    ),
  );

  /// Adds one log in timestamp order. If [maximumSize] is set and max size is
  /// reached, the oldest log is removed. Every change emits a new unmodifiable
  /// list instance.
  void add(NetSightLog log) {
    final current = _logsSubject.value;
    final values = <NetSightLog>[...current];

    if (maximumSize > 0 && values.length >= maximumSize) {
      values.removeAt(0);
    }

    if (values.isEmpty || !log.timestamp.isBefore(values.last.timestamp)) {
      values.add(log);
    } else {
      values.insert(_insertionIndex(values, log.timestamp), log);
    }

    _logsSubject.add(List.unmodifiable(values));
  }

  /// Returns the first index in the sorted [values] where [timestamp] belongs.
  int _insertionIndex(List<NetSightLog> values, DateTime timestamp) {
    var low = 0;
    var high = values.length;
    while (low < high) {
      final middle = low + ((high - low) >> 1);
      if (values[middle].timestamp.isBefore(timestamp)) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  /// Clears all logs.
  void clearLogs() =>
      _logsSubject.add(List<NetSightLog>.unmodifiable(<NetSightLog>[]));

  /// Returns raw logs from Android via ADB.
  Future<String> getAndroidRawLogs() async {
    if (OperatingSystem.isAndroid) {
      return await LogcatService.getAndroidRawLogs();
    }
    return '';
  }

  /// Clears all raw logs.
  Future<void> clearAndroidRawLogs() async {
    if (OperatingSystem.isAndroid) {
      await LogcatService.clearAndroidRawLogs();
    }
  }
}
