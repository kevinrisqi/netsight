import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_sort_option.dart';
import 'package:netsight/src/ui/calls_list/widget/call_list_item_widget.dart';
import 'package:netsight/src/ui/common/scroll_behavior.dart';
import 'package:material_ui/material_ui.dart';

/// Widget which displays calls list. It's hosted in tab in calls list page.
class CallsListScreen extends StatelessWidget {
  const CallsListScreen({
    super.key,
    required this.calls,
    this.sortOption,
    this.sortAscending = false,
    required this.onListItemClicked,
  });

  final List<NetSightHttpCall> calls;
  final CallsListSortOption? sortOption;
  final bool sortAscending;
  final void Function(NetSightHttpCall) onListItemClicked;

  /// Returns a sorted copy of [calls] based on [sortOption] and
  /// [sortAscending]. The source list is never mutated.
  ///
  /// Calls that have no value for the sorted field yet (pending calls, or
  /// calls without a response/status) are always placed last, in both
  /// directions. Ties fall back to creation time (then id) so the order is
  /// deterministic.
  static List<NetSightHttpCall> sortCalls(
    List<NetSightHttpCall> calls,
    CallsListSortOption? sortOption,
    bool sortAscending,
  ) {
    final sorted = List<NetSightHttpCall>.of(calls);
    if (sortOption == null) {
      return sorted;
    }

    int tieBreak(NetSightHttpCall a, NetSightHttpCall b) {
      final int byTime = a.createdTime.compareTo(b.createdTime);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    }

    int compareNullable<T extends Comparable<Object>>(T? a, T? b) {
      if (a == null && b == null) {
        return 0;
      }
      if (a == null) {
        return 1; // Missing values last, regardless of direction.
      }
      if (b == null) {
        return -1;
      }
      final int result = a.compareTo(b);
      return sortAscending ? result : -result;
    }

    int Function(NetSightHttpCall, NetSightHttpCall) comparator;
    switch (sortOption) {
      case CallsListSortOption.time:
        comparator = (a, b) {
          final int result = a.createdTime.compareTo(b.createdTime);
          return sortAscending ? result : -result;
        };
      case CallsListSortOption.responseTime:
        comparator = (a, b) => compareNullable<DateTime>(
          a.response?.time,
          b.response?.time,
        );
      case CallsListSortOption.responseCode:
        comparator = (a, b) =>
            compareNullable<num>(a.response?.status, b.response?.status);
      case CallsListSortOption.responseSize:
        comparator = (a, b) =>
            compareNullable<num>(a.response?.size, b.response?.size);
      case CallsListSortOption.endpoint:
        comparator = (a, b) {
          final int result = a.endpoint.compareTo(b.endpoint);
          return sortAscending ? result : -result;
        };
    }

    sorted.sort((a, b) {
      final int result = comparator(a, b);
      return result != 0 ? result : tieBreak(a, b);
    });
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    // Sorted once per build, not once per item.
    final sortedCalls = sortCalls(calls, sortOption, sortAscending);
    return ScrollConfiguration(
      behavior: CustomScrollBehavior(),
      child: ListView.builder(
        itemCount: sortedCalls.length,
        itemBuilder: (_, int index) =>
            CallListItemWidget(sortedCalls[index], onListItemClicked),
      ),
    );
  }
}
