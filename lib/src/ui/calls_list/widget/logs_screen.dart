import 'package:netsight/src/model/netsight_log.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/services/logger/netsight_logger.dart';
import 'package:netsight/src/services/share/share_service.dart';
import 'package:netsight/src/ui/calls_list/widget/empty_logs_widget.dart';
import 'package:netsight/src/ui/calls_list/widget/log_list_widget.dart';
import 'package:netsight/src/ui/calls_list/widget/raw_log_list_widget.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Screen hosted in calls list which displays logs list.
class LogsScreen extends StatefulWidget {
  const LogsScreen({
    super.key,
    required this.scrollController,
    this.netsightLogger,
    this.isAndroidRawLogsEnabled = false,
    this.rawLogsRevision = 0,
  });

  final ScrollController scrollController;
  final NetSightLogger? netsightLogger;
  final bool isAndroidRawLogsEnabled;

  /// Bump to make the raw (logcat) logs reload. The raw logs are fetched once
  /// and then kept, rather than re-read on every rebuild.
  final int rawLogsRevision;

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

/// State which keeps log filter, search query and bulk action data.
class _LogsScreenState extends State<LogsScreen>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  final Set<DiagnosticLevel> _selectedLevels = {...filterableLogLevels};

  bool _autoScrollToNewest = false;
  List<NetSightLog> _visibleLogs = const <NetSightLog>[];
  int _totalLogs = 0;
  Future<String>? _rawLogsFuture;

  // Keeps search text, level filters and auto-scroll across tab switches.
  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(LogsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rawLogsRevision != widget.rawLogsRevision ||
        oldWidget.netsightLogger != widget.netsightLogger ||
        (widget.isAndroidRawLogsEnabled && !oldWidget.isAndroidRawLogsEnabled)) {
      _rawLogsFuture = null;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final logger = widget.netsightLogger;
    if (logger == null) return const EmptyLogsWidget();

    if (widget.isAndroidRawLogsEnabled) {
      return RawLogListWidget(
        scrollController: widget.scrollController,
        getRawLogs: _rawLogsFuture ??= logger.getAndroidRawLogs(),
      );
    }

    return Column(
      children: [
        _buildToolbar(context, logger),
        Expanded(
          child: LogListWidget(
            logsStream: logger.logsStream,
            scrollController: widget.scrollController,
            levels: _selectedLevels,
            query: _searchController.text,
            autoScrollToNewest: _autoScrollToNewest,
            onVisibleLogsChanged: _onVisibleLogsChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar(BuildContext context, NetSightLogger logger) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: context.i18n(TranslationKey.logsSearchHint),
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              IconButton(
                tooltip: context.i18n(TranslationKey.logsAutoScroll),
                icon: Icon(
                  Icons.arrow_downward,
                  color: _autoScrollToNewest ? NetSightAppTheme.lightRed : null,
                ),
                onPressed: () =>
                    setState(() => _autoScrollToNewest = !_autoScrollToNewest),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              for (final level in filterableLogLevels)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(_levelLabel(context, level)),
                    selected: _selectedLevels.contains(level),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _selectedLevels.add(level);
                      } else {
                        _selectedLevels.remove(level);
                      }
                    }),
                  ),
                ),
              IconButton(
                tooltip: context.i18n(TranslationKey.logsClear),
                icon: const Icon(Icons.delete_outline),
                onPressed: logger.clearLogs,
              ),
              IconButton(
                tooltip: context.i18n(TranslationKey.logsCopyAll),
                icon: const Icon(Icons.copy_all),
                onPressed: _copyVisibleLogs,
              ),
              IconButton(
                tooltip: context.i18n(TranslationKey.logsShare),
                icon: const Icon(Icons.share),
                onPressed: _shareVisibleLogs,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Text(
            context
                .i18n(TranslationKey.logsVisibleCount)
                .replaceAll('[visible]', '${_visibleLogs.length}')
                .replaceAll('[total]', '$_totalLogs'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  String _levelLabel(BuildContext context, DiagnosticLevel level) =>
      switch (level) {
        DiagnosticLevel.debug => context.i18n(TranslationKey.logsLevelDebug),
        DiagnosticLevel.info => context.i18n(TranslationKey.logsLevelInfo),
        DiagnosticLevel.warning => context.i18n(
          TranslationKey.logsLevelWarning,
        ),
        _ => context.i18n(TranslationKey.logsLevelError),
      };

  void _onVisibleLogsChanged(List<NetSightLog> visibleLogs, int totalLogs) {
    if (!mounted) return;
    setState(() {
      _visibleLogs = visibleLogs;
      _totalLogs = totalLogs;
    });
  }

  String _visibleLogsText(BuildContext context) => _visibleLogs
      .map(
        (log) => formatNetSightLog(
          log,
          errorLabel: context.i18n(TranslationKey.logsItemError),
          stackTraceLabel: context.i18n(TranslationKey.logsItemStackTrace),
          tagLabel: context.i18n(TranslationKey.callOverviewTag),
        ),
      )
      .join('\n');

  Future<void> _copyVisibleLogs() async {
    if (_visibleLogs.isEmpty) return;
    final text = _visibleLogsText(context);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(context.i18n(TranslationKey.logsCopied))),
    );
  }

  Future<void> _shareVisibleLogs() async {
    if (_visibleLogs.isEmpty) return;
    final text = _visibleLogsText(context);
    final subject = context.i18n(TranslationKey.logsShareSubject);
    await ShareService.share(context: context, text: text, subject: subject);
  }
}
