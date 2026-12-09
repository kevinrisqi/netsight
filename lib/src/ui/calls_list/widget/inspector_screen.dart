import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_filter.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_sort_option.dart';
import 'package:netsight/src/ui/calls_list/model/search_filter.dart';
import 'package:netsight/src/ui/calls_list/widget/calls_list_filter_summary.dart';
import 'package:netsight/src/ui/calls_list/widget/calls_list_screen.dart';
import 'package:netsight/src/ui/calls_list/widget/empty_logs_widget.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Screen which is hosted in calls list page. It displays HTTP calls. It allows
/// to search call and sort items based on provided criteria.
class InspectorScreen extends StatefulWidget {
  const InspectorScreen({
    super.key,
    required this.netsightCore,
    required this.queryTextEditingController,
    required this.sortOption,
    required this.sortAscending,
    required this.onListItemPressed,
    this.filter = const CallsListFilter(),
    this.onClearFilter,
  });

  final NetSightCore netsightCore;
  final TextEditingController queryTextEditingController;
  final CallsListSortOption sortOption;
  final bool sortAscending;
  final void Function(NetSightHttpCall) onListItemPressed;
  final CallsListFilter filter;
  final VoidCallback? onClearFilter;

  @override
  State<InspectorScreen> createState() => _NetSightInspectorScreenState();
}

class _NetSightInspectorScreenState extends State<InspectorScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Column(
      children: [
        if (widget.filter.isActive && widget.onClearFilter != null)
          CallsListFilterSummary(
            filter: widget.filter,
            onClear: widget.onClearFilter!,
          ),
        Expanded(
          child: StreamBuilder<List<NetSightHttpCall>>(
            stream: widget.netsightCore.callsStream,
            builder: (context, AsyncSnapshot<List<NetSightHttpCall>> snapshot) {
              final List<NetSightHttpCall> calls = [...?snapshot.data];
              final String query = widget.queryTextEditingController.text.trim();
              if (query.isNotEmpty) {
                final filter = SearchFilter.parse(query);
                calls.removeWhere((call) => !filter.apply(call));
              }
              if (widget.filter.isActive) {
                calls.removeWhere((call) => !widget.filter.matches(call));
              }
              if (calls.isNotEmpty) {
                return CallsListScreen(
                  calls: calls,
                  sortOption: widget.sortOption,
                  sortAscending: widget.sortAscending,
                  onListItemClicked: widget.onListItemPressed,
                );
              } else {
                return EmptyLogsWidget(
                  message: widget.filter.isActive
                      ? context.i18n(TranslationKey.callsListFilterNoMatches)
                      : null,
                );
              }
            },
          ),
        ),
      ],
    );
  }
}
