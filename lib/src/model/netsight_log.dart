import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// Definition of log data holder.
@immutable
class NetSightLog extends Equatable {
  NetSightLog({
    required this.message,
    this.level = DiagnosticLevel.info,
    DateTime? timestamp,
    this.tag,
    this.error,
    this.stackTrace,
  }) : assert(
         level != DiagnosticLevel.off,
         "`DiagnosticLevel.off` is a '[special] level indicating that no "
         "diagnostics should be shown' and should not be used as a value.",
       ),
       assert(timestamp == null || !timestamp.isUtc, 'Invalid timestamp'),
       timestamp = timestamp ?? DateTime.now();

  final DiagnosticLevel level;
  final DateTime timestamp;
  final String message;
  final String? tag;
  final dynamic error;
  final StackTrace? stackTrace;

  @override
  List<Object?> get props => [
    level,
    timestamp,
    message,
    tag,
    error,
    stackTrace,
  ];
}
