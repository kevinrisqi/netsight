import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_filter.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Dialog which selects method, status and duplicate filters for calls.
class FilterDialog extends StatefulWidget {
  const FilterDialog({super.key, required this.filter});

  final CallsListFilter filter;

  @override
  State<FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<FilterDialog> {
  // Selection lives in State so it survives rebuilds of the dialog instead
  // of resetting to the filter the dialog was opened with.
  late CallsListFilter currentFilter = widget.filter;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: NetSightAppTheme.getTheme(
        NetSightAppTheme.resolveBrightness(context),
      ),
      child: Builder(
        builder: (context) {
          void toggleMethod(CallsListMethod method) => setState(() {
            final methods = <CallsListMethod>{...currentFilter.selectedMethods};
            if (!methods.remove(method)) methods.add(method);
            currentFilter = CallsListFilter(
              selectedMethods: methods,
              selectedStatusGroups: currentFilter.selectedStatusGroups,
              onlyDuplicates: currentFilter.onlyDuplicates,
            );
          });

          void toggleStatus(CallsListStatusGroup status) => setState(() {
            final statuses = <CallsListStatusGroup>{
              ...currentFilter.selectedStatusGroups,
            };
            if (!statuses.remove(status)) statuses.add(status);
            currentFilter = CallsListFilter(
              selectedMethods: currentFilter.selectedMethods,
              selectedStatusGroups: statuses,
              onlyDuplicates: currentFilter.onlyDuplicates,
            );
          });

          void toggleDuplicates(bool value) => setState(() {
            currentFilter = CallsListFilter(
              selectedMethods: currentFilter.selectedMethods,
              selectedStatusGroups: currentFilter.selectedStatusGroups,
              onlyDuplicates: value,
            );
          });

          return AlertDialog(
            title: Text(context.i18n(TranslationKey.filterDialogTitle)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.i18n(TranslationKey.filterDialogMethods)),
                  const SizedBox(height: 8),
                  Wrap(
                    children: CallsListMethod.values
                        .map(
                          (method) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              key: ValueKey('filter-method-${method.name}'),
                              label: Text(filterMethodName(context, method)),
                              selected: currentFilter.selectedMethods.contains(
                                method,
                              ),
                              onSelected: (_) => toggleMethod(method),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const Divider(),
                  Text(context.i18n(TranslationKey.filterDialogStatuses)),
                  const SizedBox(height: 8),
                  Wrap(
                    children: CallsListStatusGroup.values
                        .map(
                          (status) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              key: ValueKey('filter-status-${status.name}'),
                              label: Text(filterStatusName(context, status)),
                              selected: currentFilter.selectedStatusGroups
                                  .contains(status),
                              onSelected: (_) => toggleStatus(status),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const Divider(),
                  Row(
                    children: [
                      Text(context.i18n(TranslationKey.filterDialogDuplicates)),
                      const SizedBox(width: 8),
                      Switch(
                        value: currentFilter.onlyDuplicates,
                        activeThumbColor: Colors.white,
                        onChanged: toggleDuplicates,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() {
                    currentFilter = const CallsListFilter();
                  });
                },
                child: Text(context.i18n(TranslationKey.filterDialogReset)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(currentFilter),
                child: Text(context.i18n(TranslationKey.filterDialogApply)),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Returns localized label for [method].
String filterMethodName(BuildContext context, CallsListMethod method) =>
    switch (method) {
      CallsListMethod.get => context.i18n(TranslationKey.filterMethodGet),
      CallsListMethod.post => context.i18n(TranslationKey.filterMethodPost),
      CallsListMethod.put => context.i18n(TranslationKey.filterMethodPut),
      CallsListMethod.patch => context.i18n(TranslationKey.filterMethodPatch),
      CallsListMethod.delete => context.i18n(TranslationKey.filterMethodDelete),
      CallsListMethod.head => context.i18n(TranslationKey.filterMethodHead),
      CallsListMethod.options => context.i18n(TranslationKey.filterMethodOptions),
      CallsListMethod.other => context.i18n(TranslationKey.filterMethodOther),
    };

/// Returns localized label for [status].
String filterStatusName(BuildContext context, CallsListStatusGroup status) =>
    switch (status) {
      CallsListStatusGroup.pending => context.i18n(
        TranslationKey.filterStatusPending,
      ),
      CallsListStatusGroup.information => context.i18n(
        TranslationKey.filterStatus100,
      ),
      CallsListStatusGroup.success => context.i18n(
        TranslationKey.filterStatus200,
      ),
      CallsListStatusGroup.redirection => context.i18n(
        TranslationKey.filterStatus300,
      ),
      CallsListStatusGroup.clientError => context.i18n(
        TranslationKey.filterStatus400,
      ),
      CallsListStatusGroup.serverError => context.i18n(
        TranslationKey.filterStatus500,
      ),
      CallsListStatusGroup.error => context.i18n(
        TranslationKey.filterStatusError,
      ),
    };
