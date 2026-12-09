import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_filter.dart';
import 'package:netsight/src/ui/calls_list/widget/filter_dialog.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Dismissible summary shown above the calls list when filters are active.
class CallsListFilterSummary extends StatelessWidget {
  const CallsListFilterSummary({
    super.key,
    required this.filter,
    required this.onClear,
  });

  final CallsListFilter filter;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: NetSightAppTheme.lightRed.withValues(alpha: 0.12),
      child: Row(
        children: [
          const Icon(
            Icons.filter_list,
            size: 18,
            color: NetSightAppTheme.lightRed,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 4,
              children: [
                for (final method in filter.selectedMethods)
                  Chip(
                    label: Text(filterMethodName(context, method)),
                    visualDensity: VisualDensity.compact,
                  ),
                for (final status in filter.selectedStatusGroups)
                  Chip(
                    label: Text(filterStatusName(context, status)),
                    visualDensity: VisualDensity.compact,
                  ),
                if (filter.onlyDuplicates)
                  Chip(
                    label: Text(
                      context.i18n(TranslationKey.filterDialogDuplicates),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: context.i18n(TranslationKey.callsListFilterClear),
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}
