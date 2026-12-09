// ignore_for_file: use_build_context_synchronously

import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/call_details/model/call_details_tab.dart';
import 'package:netsight/src/ui/call_details/widget/call_error_screen.dart';
import 'package:netsight/src/ui/call_details/widget/call_details_fab.dart';
import 'package:netsight/src/ui/call_details/widget/call_overview_screen.dart';
import 'package:netsight/src/ui/call_details/widget/call_request_screen.dart';
import 'package:netsight/src/ui/call_details/widget/call_response_screen.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/page.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:collection/collection.dart' show IterableExtension;
import 'package:material_ui/material_ui.dart';

/// Call details page which displays 4 tabs: overview, request, response, error.
class CallDetailsPage extends StatefulWidget {
  final NetSightHttpCall call;
  final NetSightCore core;

  const CallDetailsPage({required this.call, required this.core, super.key});

  @override
  State<StatefulWidget> createState() => _NetSightCallDetailsPageState();
}

/// State of call details page.
class _NetSightCallDetailsPageState extends State<CallDetailsPage>
    with SingleTickerProviderStateMixin {
  NetSightHttpCall get call => widget.call;

  @override
  Widget build(BuildContext context) {
    return BasePage(
      core: widget.core,
      child: StreamBuilder<List<NetSightHttpCall>>(
        stream: widget.core.callsStream,
        initialData: [widget.call],
        builder:
            (context, AsyncSnapshot<List<NetSightHttpCall>> callsSnapshot) {
              if (callsSnapshot.hasData && !callsSnapshot.hasError) {
                final NetSightHttpCall? call = callsSnapshot.data
                    ?.firstWhereOrNull(
                      (NetSightHttpCall snapshotCall) =>
                          snapshotCall.id == widget.call.id,
                    );
                if (call != null) {
                  return DefaultTabController(
                    length: 4,
                    child: Scaffold(
                      appBar: AppBar(
                        bottom: TabBar(
                          indicatorColor: NetSightAppTheme.lightRed,
                          tabs: NetSightCallDetailsTabItem.values.map((item) {
                            return Tab(
                              icon: _getTabIcon(item: item),
                              text: _getTabName(item: item),
                            );
                          }).toList(),
                        ),
                        title: Text(
                          '${context.i18n(TranslationKey.netsight)} -'
                          ' ${context.i18n(TranslationKey.callDetails)}',
                        ),
                      ),
                      body: ValueListenableBuilder(
                        valueListenable: widget.core.visibility,
                        builder: (context, _, _) => TabBarView(
                          children: [
                            CallOverviewScreen(
                              call: widget.call,
                              visibility: widget.core.visibility,
                            ),
                            CallRequestScreen(
                              call: widget.call,
                              visibility: widget.core.visibility,
                            ),
                            CallResponseScreen(
                              call: widget.call,
                              visibility: widget.core.visibility,
                            ),
                            CallErrorScreen(call: widget.call),
                          ],
                        ),
                      ),
                      floatingActionButton: CallDetailsFab(
                        call: widget.call,
                        core: widget.core,
                      ),
                    ),
                  );
                }
              }

              return Center(
                child: Text(context.i18n(TranslationKey.callDetailsEmpty)),
              );
            },
      ),
    );
  }

  /// Called when share button has been pressed. It encodes the [widget.call]
  /// and tries to invoke system action to share it.

  /// Get tab name based on [item] type.
  String _getTabName({required NetSightCallDetailsTabItem item}) {
    switch (item) {
      case NetSightCallDetailsTabItem.overview:
        return context.i18n(TranslationKey.callDetailsOverview);
      case NetSightCallDetailsTabItem.request:
        return context.i18n(TranslationKey.callDetailsRequest);
      case NetSightCallDetailsTabItem.response:
        return context.i18n(TranslationKey.callDetailsResponse);
      case NetSightCallDetailsTabItem.error:
        return context.i18n(TranslationKey.callDetailsError);
    }
  }

  /// Get tab icon based on [item] type.
  Icon _getTabIcon({required NetSightCallDetailsTabItem item}) {
    switch (item) {
      case NetSightCallDetailsTabItem.overview:
        return const Icon(Icons.info_outline);
      case NetSightCallDetailsTabItem.request:
        return const Icon(Icons.arrow_upward);
      case NetSightCallDetailsTabItem.response:
        return const Icon(Icons.arrow_downward);
      case NetSightCallDetailsTabItem.error:
        return const Icon(Icons.warning);
    }
  }
}
