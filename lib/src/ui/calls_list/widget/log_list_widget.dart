import 'dart:convert';

import 'package:netsight/src/model/netsight_log.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/calls_list/widget/empty_logs_widget.dart';
import 'package:netsight/src/ui/calls_list/widget/error_logs_widget.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/scroll_behavior.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Log levels offered by the logger filter.
const Set<DiagnosticLevel> filterableLogLevels = <DiagnosticLevel>{
  DiagnosticLevel.debug,
  DiagnosticLevel.info,
  DiagnosticLevel.warning,
  DiagnosticLevel.error,
};

/// Filters [logs] by selected [levels] and a case-insensitive [query] matched
/// against message, tag and error text.
List<NetSightLog> filterNetSightLogs({
  required Iterable<NetSightLog> logs,
  required Set<DiagnosticLevel> levels,
  required String query,
}) {
  final needle = query.trim().toLowerCase();

  return logs.where((log) {
    if (!levels.contains(log.level)) return false;
    if (needle.isEmpty) return true;
    return _matches(log.message, needle) ||
        _matches(log.tag, needle) ||
        _matches(stringifyLogValue(log.error), needle);
  }).toList();
}

bool _matches(String? value, String needle) =>
    value != null && value.toLowerCase().contains(needle);

/// Formats one log for clipboard, share and console-independent exports.
String formatNetSightLog(
  NetSightLog log, {
  required String errorLabel,
  required String stackTraceLabel,
  String? tagLabel,
}) {
  final error = stringifyLogValue(log.error);
  final stackTrace = stringifyLogValue(log.stackTrace);
  final buffer = StringBuffer()..writeln('${log.timestamp}: ${log.message}');
  if (log.tag != null && log.tag!.isNotEmpty) {
    buffer.writeln('${tagLabel ?? 'Tag:'} ${log.tag}');
  }
  if (error != null) buffer.writeln('$errorLabel $error');
  if (stackTrace != null) buffer.writeln('$stackTraceLabel: $stackTrace');
  return buffer.toString();
}

/// Converts arbitrary error/stack trace values into readable text.
String? stringifyLogValue(dynamic object) {
  if (object == null) return null;
  if (object is String) return object.trim();
  if (object is DiagnosticsNode) return object.toStringDeep();

  try {
    // ignore: avoid_dynamic_calls
    object.toJson();

    dynamic toEncodable(dynamic value) {
      try {
        // ignore: avoid_dynamic_calls
        return value.toJson();
      } catch (_) {
        try {
          return '$value';
        } catch (_) {
          return describeIdentity(value);
        }
      }
    }

    return JsonEncoder.withIndent('  ', toEncodable).convert(object);
  } catch (_) {}

  try {
    return '$object'.trim();
  } catch (_) {
    return describeIdentity(object);
  }
}

/// Widget which renders log list for calls list page.
class LogListWidget extends StatefulWidget {
  const LogListWidget({
    required this.logsStream,
    required this.scrollController,
    this.levels = filterableLogLevels,
    this.query = '',
    this.autoScrollToNewest = false,
    this.onVisibleLogsChanged,
    super.key,
  });

  final Stream<List<NetSightLog>>? logsStream;
  final ScrollController? scrollController;
  final Set<DiagnosticLevel> levels;
  final String query;
  final bool autoScrollToNewest;
  final void Function(List<NetSightLog> visibleLogs, int totalLogs)?
  onVisibleLogsChanged;

  @override
  State<LogListWidget> createState() => _NetSightLogListWidgetState();
}

/// State for logs list widget.
class _NetSightLogListWidgetState extends State<LogListWidget> {
  List<NetSightLog>? _lastEmittedLogs;
  List<NetSightLog>? _lastReportedLogs;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<NetSightLog>>(
      stream: widget.logsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.none ||
            snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return const ErrorLogsWidget();
        }

        final logs = snapshot.data ?? [];
        final filteredLogs = filterNetSightLogs(
          logs: logs,
          levels: widget.levels,
          query: widget.query,
        );

        _autoScrollIfNeeded(logs);
        _reportVisibleLogs(filteredLogs, logs.length);

        if (logs.isEmpty) {
          return const EmptyLogsWidget();
        }
        if (filteredLogs.isEmpty) {
          return Center(
            child: Text(context.i18n(TranslationKey.logsNoMatches)),
          );
        }

        return ScrollConfiguration(
          behavior: CustomScrollBehavior(),
          child: ListView.builder(
            controller: widget.scrollController,
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: filteredLogs.length,
            itemBuilder: (context, i) =>
                _NetSightLogEntryWidget(filteredLogs[i], query: widget.query),
          ),
        );
      },
    );
  }

  void _autoScrollIfNeeded(List<NetSightLog> logs) {
    final hasChanged = !identical(_lastEmittedLogs, logs);
    _lastEmittedLogs = logs;

    if (!hasChanged || !widget.autoScrollToNewest) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = widget.scrollController;
      if (!mounted || controller == null || !controller.hasClients) return;
      controller.jumpTo(controller.position.maxScrollExtent);
    });
  }

  void _reportVisibleLogs(List<NetSightLog> visibleLogs, int totalLogs) {
    final callback = widget.onVisibleLogsChanged;
    if (callback == null) return;
    if (_lastReportedLogs != null &&
        _sameLogs(_lastReportedLogs!, visibleLogs) &&
        _lastReportedTotal == totalLogs) {
      return;
    }

    _lastReportedLogs = visibleLogs;
    _lastReportedTotal = totalLogs;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback(visibleLogs, totalLogs);
    });
  }

  int? _lastReportedTotal;

  bool _sameLogs(List<NetSightLog> first, List<NetSightLog> second) {
    if (identical(first, second)) return true;
    if (first.length != second.length) return false;
    for (var i = 0; i < first.length; i++) {
      if (first[i] != second[i]) return false;
    }
    return true;
  }
}

/// Widget which renders one log entry in logs list.
class _NetSightLogEntryWidget extends StatelessWidget {
  _NetSightLogEntryWidget(this.log, {required this.query})
    : super(key: ValueKey(log));

  final NetSightLog log;
  final String query;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    final String rawTimestamp = log.timestamp.toString();
    final int timeStartIndex = rawTimestamp.indexOf(' ') + 1;
    final String formattedTimestamp = rawTimestamp.substring(timeStartIndex);

    final Color color = _getTextColor(context);
    final Text content = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: formattedTimestamp,
            style: textTheme.bodySmall?.copyWith(
              color: color.withValues(alpha: 0.6),
              fontFeatures: [const FontFeature.tabularFigures()],
            ),
          ),
          _highlighted(' ${log.message}', query),
          ..._toText(
            context,
            context.i18n(TranslationKey.logsItemError),
            log.error,
          ),
          ..._toText(
            context,
            context.i18n(TranslationKey.logsItemStackTrace),
            log.stackTrace,
            addLineBreakAfterTitle: true,
          ),
        ],
        style: TextStyle(color: color),
      ),
    );

    return InkWell(
      onLongPress: () => _copyToClipboard(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_getLogIcon(log.level), size: 16, color: color),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (log.tag != null && log.tag!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Chip(
                        label: Text.rich(_highlighted(log.tag!, query)),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                    ),
                  content,
                ],
              ),
            ),
            IconButton(
              tooltip: context.i18n(TranslationKey.logsCopy),
              icon: const Icon(Icons.copy, size: 16),
              visualDensity: VisualDensity.compact,
              onPressed: () => _copyToClipboard(context),
            ),
          ],
        ),
      ),
    );
  }

  /// Formats log entry.
  List<InlineSpan> _toText(
    BuildContext context,
    String title,
    dynamic object, {
    bool addLineBreakAfterTitle = false,
  }) {
    final String? string = stringifyLogValue(object);
    if (string == null) return [];

    return [
      TextSpan(
        text: '\n$title:${addLineBreakAfterTitle ? '\n' : ' '}',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      _highlighted(string, query),
    ];
  }

  TextSpan _highlighted(String text, String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return TextSpan(text: text);

    final lowerText = text.toLowerCase();
    final spans = <InlineSpan>[];
    var start = 0;
    while (start <= text.length) {
      final index = lowerText.indexOf(needle, start);
      if (index == -1) {
        spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (index > start) {
        spans.add(TextSpan(text: text.substring(start, index)));
      }
      spans.add(
        TextSpan(
          text: text.substring(index, index + needle.length),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            backgroundColor: Color(0xFFFFEB3B),
            // Explicit dark text: the inherited log colour can be white in
            // dark mode, which is unreadable on the yellow highlight.
            color: Colors.black87,
          ),
        ),
      );
      start = index + needle.length;
    }

    return TextSpan(children: spans);
  }

  /// Returns text color based on log level.
  Color _getTextColor(BuildContext context) {
    return NetSightAppTheme.getLogTextColor(context, log.level);
  }

  /// Returns icon based on log level.
  IconData _getLogIcon(DiagnosticLevel level) => switch (level) {
    DiagnosticLevel.hidden => Icons.all_inclusive_outlined,
    DiagnosticLevel.fine => Icons.bubble_chart_outlined,
    DiagnosticLevel.debug => Icons.bug_report_outlined,
    DiagnosticLevel.info => Icons.info_outline,
    DiagnosticLevel.warning => Icons.warning_outlined,
    DiagnosticLevel.hint => Icons.privacy_tip_outlined,
    DiagnosticLevel.summary => Icons.subject,
    DiagnosticLevel.error => Icons.error_outlined,
    DiagnosticLevel.off => Icons.not_interested_outlined,
  };

  /// Copies this log to clipboard.
  Future<void> _copyToClipboard(BuildContext context) async {
    final text = formatNetSightLog(
      log,
      errorLabel: context.i18n(TranslationKey.logsItemError),
      stackTraceLabel: context.i18n(TranslationKey.logsItemStackTrace),
      tagLabel: context.i18n(TranslationKey.callOverviewTag),
    );

    await Clipboard.setData(ClipboardData(text: text));

    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.i18n(TranslationKey.logsCopied))),
      );
    }
  }
}
