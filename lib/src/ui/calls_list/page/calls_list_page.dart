// ignore_for_file: use_build_context_synchronously

import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/export/export_service.dart';
import 'package:netsight/src/export/har_exporter.dart';
import 'package:netsight/src/export/text_exporter.dart';
import 'package:netsight/src/utils/operating_system.dart';
import 'package:netsight/src/model/export_format.dart';
import 'package:netsight/src/model/export_result.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/call_details/model/menu_item.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_sort_option.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_tab_item.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_filter.dart';
import 'package:netsight/src/ui/calls_list/widget/filter_dialog.dart';
import 'package:netsight/src/ui/calls_list/widget/inspector_screen.dart';
import 'package:netsight/src/ui/calls_list/widget/sort_dialog.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_general_dialog.dart';
import 'package:netsight/src/ui/common/export_format_dialog.dart';
import 'package:netsight/src/ui/common/navigation.dart';
import 'package:netsight/src/ui/common/page.dart';
import 'package:netsight/src/ui/calls_list/widget/logs_screen.dart';
import 'package:netsight/src/ui/calls_list/widget/timeline_screen.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_file/open_file.dart';

/// Page which displays list of calls caught by NetSight. It displays tab view
/// where calls and logs can be inspected. It allows to sort calls, delete calls
/// and search calls.
class CallsListPage extends StatefulWidget {
  final NetSightCore core;

  const CallsListPage({required this.core, super.key});

  @override
  State<CallsListPage> createState() => _NetSightCallsListPageState();
}

class _NetSightCallsListPageState extends State<CallsListPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController _queryTextEditingController =
      TextEditingController();
  final List<CallsListTabItem> _tabItems = CallsListTabItem.values;
  final ScrollController _scrollController = ScrollController();
  late final TabController _tabController;

  CallsListSortOption _sortOption = CallsListSortOption.time;
  bool _sortAscending = false;
  bool _searchEnabled = false;
  bool isAndroidRawLogsEnabled = false;
  int _rawLogsRevision = 0;
  int _selectedIndex = 0;
  CallsListFilter _filter = const CallsListFilter();

  NetSightCore get netsightCore => widget.core;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(
      vsync: this,
      length: _tabItems.length,
      initialIndex: _tabItems.first.index,
    );

    _tabController.addListener(_onTabControllerChanged);
  }

  /// The controller notifies on every animation tick; only react when the
  /// selected tab actually changed.
  void _onTabControllerChanged() {
    final index = _tabController.index;
    if (index != _selectedIndex) {
      _onTabChanged(index);
    }
  }

  @override
  void dispose() {
    _queryTextEditingController.dispose();
    _tabController.removeListener(_onTabControllerChanged);
    _tabController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  /// Returns [true] when logger tab is opened.
  bool get isLoggerTab => _selectedIndex == 1;

  @override
  Widget build(BuildContext context) {
    return BasePage(
      core: netsightCore,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: context.i18n(TranslationKey.callsListBack),
            onPressed: _onBackPressed,
          ),
          title: _searchEnabled
              ? _SearchTextField(
                  textEditingController: _queryTextEditingController,
                  onChanged: _updateSearchQuery,
                )
              : Text(context.i18n(TranslationKey.netsight)),
          actions: isLoggerTab
              ? <Widget>[
                  if (isAndroidRawLogsEnabled)
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: context.i18n(TranslationKey.logsRefresh),
                      onPressed: _onLogsRefreshPressed,
                    ),
                  IconButton(
                    icon: const Icon(Icons.terminal),
                    tooltip: context.i18n(TranslationKey.callsListRawLogsToggle),
                    onPressed: _onLogsChangePressed,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete),
                    tooltip: context.i18n(TranslationKey.logsClear),
                    onPressed: _onClearLogsPressed,
                  ),
                ]
              : <Widget>[
                  if (_searchEnabled)
                    IconButton(
                      icon: const Icon(Icons.help_outline),
                      tooltip: context.i18n(TranslationKey.callsListSearchHelp),
                      onPressed: _showSearchHelpDialog,
                    ),
                  IconButton(
                    icon: const Icon(Icons.search),
                    tooltip: context.i18n(TranslationKey.callsListSearch),
                    onPressed: _onSearchPressed,
                  ),
                  IconButton(
                    icon: Badge(
                      isLabelVisible: _filter.isActive,
                      child: const Icon(Icons.filter_list),
                    ),
                    tooltip: context.i18n(TranslationKey.callsListFilter),
                    onPressed: _onFilterPressed,
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings),
                    tooltip: context.i18n(TranslationKey.settingsTitle),
                    onPressed: _onSettingsPressed,
                  ),
                  _ContextMenuButton(onMenuItemSelected: _onMenuItemSelected),
                ],
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: NetSightAppTheme.lightRed,
            tabs: CallsListTabItem.values.map((item) {
              return Tab(text: _getTabName(item: item));
            }).toList(),
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            InspectorScreen(
              netsightCore: netsightCore,
              queryTextEditingController: _queryTextEditingController,
              sortOption: _sortOption,
              sortAscending: _sortAscending,
              onListItemPressed: _onListItemPressed,
              filter: _filter,
              onClearFilter: _onClearFilterPressed,
            ),
            LogsScreen(
              scrollController: _scrollController,
              netsightLogger: widget.core.configuration.netsightLogger,
              isAndroidRawLogsEnabled: isAndroidRawLogsEnabled,
              rawLogsRevision: _rawLogsRevision,
            ),
            TimelineScreen(
              netsightCore: netsightCore,
              onListItemPressed: _onListItemPressed,
              isActive: _selectedIndex == CallsListTabItem.timeline.index,
            ),
          ],
        ),
        floatingActionButton: isLoggerTab
            ? _LoggerFloatingActionButtons(scrollLogsList: _scrollLogsList)
            : const SizedBox(),
      ),
    );
  }

  /// Get tab name based on [item] type.
  String _getTabName({required CallsListTabItem item}) {
    switch (item) {
      case CallsListTabItem.inspector:
        return context.i18n(TranslationKey.callsListInspector);
      case CallsListTabItem.logger:
        return context.i18n(TranslationKey.callsListLogger);
      case CallsListTabItem.timeline:
        return context.i18n(TranslationKey.callsListTimeline);
    }
  }

  /// Called when back button has been pressed. It navigates back to original
  /// application.
  void _onBackPressed() {
    Navigator.of(context).pop();
  }

  /// Called when clear logs has been pressed. It displays dialog and awaits for
  /// user confirmation.
  void _onClearLogsPressed() => NetSightGeneralDialog.show(
    context: context,
    title: context.i18n(TranslationKey.callsListDeleteLogsDialogTitle),
    description: context.i18n(
      TranslationKey.callsListDeleteLogsDialogDescription,
    ),
    firstButtonTitle: context.i18n(TranslationKey.callsListNo),
    secondButtonTitle: context.i18n(TranslationKey.callsListYes),
    secondButtonAction: _onLogsClearPressed,
  );

  /// Called when logs type mode pressed.
  void _onLogsChangePressed() => setState(() {
    isAndroidRawLogsEnabled = !isAndroidRawLogsEnabled;
  });

  /// Called when logs clear button has been pressed.
  Future<void> _onLogsClearPressed() async {
    final logger = widget.core.configuration.netsightLogger;
    if (isAndroidRawLogsEnabled) {
      await logger.clearAndroidRawLogs();
      if (!mounted) return;
      // The raw logs future is memoized; ask the logs tab to reload it.
      setState(() => _rawLogsRevision++);
    } else {
      logger.clearLogs();
      setState(() {});
    }
  }

  /// Called when the raw logs refresh button has been pressed.
  void _onLogsRefreshPressed() => setState(() => _rawLogsRevision++);

  /// Called when search button. It displays search text field.
  void _onSearchPressed() => setState(() {
    _searchEnabled = !_searchEnabled;
    if (!_searchEnabled) {
      _queryTextEditingController.text = '';
    }
  });

  /// Displays dialog with search help.
  void _showSearchHelpDialog() {
    NetSightGeneralDialog.show(
      context: context,
      title: context.i18n(TranslationKey.searchHelpTitle),
      description: context.i18n(TranslationKey.searchHelpDescription),
    );
  }

  /// Called on tab has been changed.
  void _onTabChanged(int index) => setState(() {
    _selectedIndex = index;
    if (_selectedIndex == 1) {
      _searchEnabled = false;
      _queryTextEditingController.text = '';
    }
  });

  /// Called when menu item from overflow menu has been pressed.
  void _onMenuItemSelected(NetSightCallDetailsMenuItemType menuItem) {
    switch (menuItem) {
      case NetSightCallDetailsMenuItemType.sort:
        _onSortPressed();
      case NetSightCallDetailsMenuItemType.delete:
        _onRemovePressed();
      case NetSightCallDetailsMenuItemType.stats:
        _onStatsPressed();
      case NetSightCallDetailsMenuItemType.save:
        _onExportPressed();
    }
  }

  /// Called when item from the list has been pressed. It opens details page.
  void _onListItemPressed(NetSightHttpCall call) =>
      Navigation.navigateToCallDetails(call: call, core: netsightCore);

  /// Called when remove all calls button has been pressed.
  void _onRemovePressed() => NetSightGeneralDialog.show(
    context: context,
    title: context.i18n(TranslationKey.callsListDeleteCallsDialogTitle),
    description: context.i18n(
      TranslationKey.callsListDeleteCallsDialogDescription,
    ),
    firstButtonTitle: context.i18n(TranslationKey.callsListNo),
    firstButtonAction: () => <String, dynamic>{},
    secondButtonTitle: context.i18n(TranslationKey.callsListYes),
    secondButtonAction: _removeCalls,
  );

  /// Removes all calls from NetSight.
  void _removeCalls() => netsightCore.removeCalls();

  /// Called when stats button has been pressed. Navigates to stats page.
  void _onStatsPressed() {
    Navigation.navigateToStats(core: netsightCore);
  }

  /// Called when settings button has been pressed. Navigates to settings page.
  void _onSettingsPressed() {
    Navigation.navigateToSettings(core: netsightCore);
  }

  /// Called when save to file has been pressed. It saves data to file.
  void _onExportPressed() async {
    if (!mounted) return;

    final format = await ExportFormatDialog.show(context);
    if (format == null) return;

    final result = await ExportService.exportCalls(
      context: context,
      calls: netsightCore.getCalls(),
      visibility: netsightCore.visibility.effective,
      exporter: format == ExportFormat.txt ? TextExporter() : HarExporter(),
    );

    if (!mounted) return;
    if (result.success && result.path != null) {
      NetSightGeneralDialog.show(
        context: context,
        title: context.i18n(TranslationKey.saveSuccessTitle),
        description: context
            .i18n(TranslationKey.saveSuccessDescription)
            .replaceAll("[path]", result.path!),
        secondButtonTitle: OperatingSystem.isAndroid
            ? context.i18n(TranslationKey.saveSuccessView)
            : null,
        secondButtonAction: () =>
            OperatingSystem.isAndroid ? OpenFile.open(result.path!) : null,
      );
    } else {
      final [String title, String description] = switch (result.error) {
        ExportResultError.logGenerate => [
          context.i18n(TranslationKey.saveDialogPermissionErrorTitle),
          context.i18n(TranslationKey.saveDialogPermissionErrorDescription),
        ],
        ExportResultError.empty => [
          context.i18n(TranslationKey.saveDialogEmptyErrorTitle),
          context.i18n(TranslationKey.saveDialogEmptyErrorDescription),
        ],
        ExportResultError.permission => [
          context.i18n(TranslationKey.saveDialogPermissionErrorTitle),
          context.i18n(TranslationKey.saveDialogPermissionErrorDescription),
        ],
        ExportResultError.file => [
          context.i18n(TranslationKey.saveDialogFileSaveErrorTitle),
          context.i18n(TranslationKey.saveDialogFileSaveErrorDescription),
        ],
        _ => ["", ""],
      };

      NetSightGeneralDialog.show(
        context: context,
        title: title,
        description: description,
      );
    }
  }

  /// Filters calls based on query.
  void _updateSearchQuery(String query) => setState(() {});

  /// Called when sort button has been pressed. It opens dialog where filters
  /// can be picked.
  Future<void> _onSortPressed() async {
    NetSightSortDialogResult? result =
        await NetSightGeneralDialog.showNetSightDialog<
          NetSightSortDialogResult
        >(
          context: context,
          builder: (_) => SortDialog(
            sortOption: _sortOption,
            sortAscending: _sortAscending,
          ),
        );
    if (result != null) {
      setState(() {
        _sortOption = result.sortOption;
        _sortAscending = result.sortAscending;
      });
    }
  }

  /// Called when filter button has been pressed. It opens dialog where call
  /// method, status and duplicate filters can be picked.
  Future<void> _onFilterPressed() async {
    final CallsListFilter? result = await NetSightGeneralDialog
        .showNetSightDialog<CallsListFilter>(
          context: context,
          builder: (_) => FilterDialog(filter: _filter),
        );
    if (result != null) {
      setState(() {
        _filter = result;
      });
    }
  }

  /// Clears all active call filters.
  void _onClearFilterPressed() => setState(() {
    _filter = const CallsListFilter();
  });

  /// Scrolls logs list based on [top] parameter.
  void _scrollLogsList(bool top) => top ? _scrollToTop() : _scrollToBottom();

  /// Scrolls logs list to the top.
  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.minScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.ease,
      );
    }
  }

  /// Scrolls logs list to the bottom.
  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.ease,
      );
    }
  }
}

/// Text field displayed in app bar. Used to search call logs.
class _SearchTextField extends StatelessWidget {
  const _SearchTextField({
    required this.textEditingController,
    required this.onChanged,
  });

  final TextEditingController textEditingController;
  final void Function(String) onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: textEditingController,
      autofocus: true,
      decoration: InputDecoration(
        hintText: context.i18n(TranslationKey.callsListSearchHint),
        hintStyle: const TextStyle(fontSize: 16, color: NetSightAppTheme.grey),
        border: InputBorder.none,
      ),
      style: const TextStyle(fontSize: 16),
      onChanged: onChanged,
    );
  }
}

/// Menu button displayed in app bar. It displays overflow menu with additional
/// actions.
class _ContextMenuButton extends StatelessWidget {
  const _ContextMenuButton({required this.onMenuItemSelected});

  final void Function(NetSightCallDetailsMenuItemType) onMenuItemSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<NetSightCallDetailsMenuItemType>(
      onSelected: onMenuItemSelected,
      itemBuilder: (BuildContext context) => [
        for (final NetSightCallDetailsMenuItemType item
            in NetSightCallDetailsMenuItemType.values)
          PopupMenuItem<NetSightCallDetailsMenuItemType>(
            value: item,
            child: Row(
              children: [
                Icon(
                  _getIcon(itemType: item),
                  color: NetSightAppTheme.lightRed,
                ),
                const Padding(padding: EdgeInsets.only(left: 10)),
                Text(_getTitle(context: context, itemType: item)),
              ],
            ),
          ),
      ],
    );
  }

  /// Get title of the menu item based on [itemType].
  String _getTitle({
    required BuildContext context,
    required NetSightCallDetailsMenuItemType itemType,
  }) {
    switch (itemType) {
      case NetSightCallDetailsMenuItemType.sort:
        return context.i18n(TranslationKey.callsListSort);
      case NetSightCallDetailsMenuItemType.delete:
        return context.i18n(TranslationKey.callsListDelete);
      case NetSightCallDetailsMenuItemType.stats:
        return context.i18n(TranslationKey.callsListStats);
      case NetSightCallDetailsMenuItemType.save:
        return context.i18n(TranslationKey.callsListSave);
    }
  }

  /// Get icon of the menu item based [itemType].
  IconData _getIcon({required NetSightCallDetailsMenuItemType itemType}) {
    switch (itemType) {
      case NetSightCallDetailsMenuItemType.sort:
        return Icons.sort;
      case NetSightCallDetailsMenuItemType.delete:
        return Icons.delete;
      case NetSightCallDetailsMenuItemType.stats:
        return Icons.insert_chart;
      case NetSightCallDetailsMenuItemType.save:
        return Icons.save;
    }
  }
}

/// FAB buttons used to scroll logs. Displayed only in logs tab.
class _LoggerFloatingActionButtons extends StatelessWidget {
  const _LoggerFloatingActionButtons({required this.scrollLogsList});

  final void Function(bool) scrollLogsList;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        FloatingActionButton(
          heroTag: null,
          tooltip: context.i18n(TranslationKey.callsListScrollTop),
          backgroundColor: NetSightAppTheme.lightRed,
          onPressed: () => scrollLogsList(true),
          child: const Icon(Icons.arrow_upward, color: NetSightAppTheme.white),
        ),
        const SizedBox(height: 8),
        FloatingActionButton(
          heroTag: null,
          tooltip: context.i18n(TranslationKey.callsListScrollBottom),
          backgroundColor: NetSightAppTheme.lightRed,
          onPressed: () => scrollLogsList(false),
          child: const Icon(
            Icons.arrow_downward,
            color: NetSightAppTheme.white,
          ),
        ),
      ],
    );
  }
}
