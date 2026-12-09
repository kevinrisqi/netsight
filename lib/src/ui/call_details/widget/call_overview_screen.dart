import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/utils/conversion_utils.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/call_details/widget/call_hidden_row.dart';
import 'package:netsight/src/ui/call_details/widget/call_list_row.dart';
import 'package:netsight/src/ui/call_details/widget/call_section_header.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_copy_helper.dart';
import 'package:netsight/src/ui/common/scroll_behavior.dart';
import 'package:netsight/src/utils/netsight_copy_utils.dart';
import 'package:material_ui/material_ui.dart';

/// Screen which displays call overview data, for example method, server.
class CallOverviewScreen extends StatelessWidget {
  final NetSightHttpCall call;
  final NetSightVisibilityController? visibility;

  const CallOverviewScreen({super.key, required this.call, this.visibility});

  bool _hidden(NetSightVisibilitySection section) =>
      visibility?.isHidden(section) ?? false;

  @override
  Widget build(BuildContext context) {
    final effective = visibility?.effective ?? const NetSightVisibilityConfig();
    return Container(
      padding: const EdgeInsets.all(6),
      child: ScrollConfiguration(
        behavior: CustomScrollBehavior(),
        child: SelectionArea(
          child: ListView(
            children: [
              CallListRow(
                name: context.i18n(TranslationKey.callOverviewMethod),
                value: call.method,
              ),
              if (_hidden(NetSightVisibilitySection.hideServer))
                CallHiddenRow(
                  name: context.i18n(TranslationKey.callOverviewServer),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CallSectionHeader(
                      label: context.i18n(TranslationKey.callOverviewServer),
                      onCopy: () => NetSightCopyHelper.copy(
                        context,
                        NetSightCopyUtils.fullUrl(call, visibility: effective),
                        context.i18n(TranslationKey.copyFullUrl),
                      ),
                      copyKey: const ValueKey('copy-overview-full-url'),
                    ),
                    SelectableText(call.server),
                  ],
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CallSectionHeader(
                    label: context.i18n(TranslationKey.callOverviewEndpoint),
                    onCopy: () => NetSightCopyHelper.copy(
                      context,
                      NetSightCopyUtils.endpoint(call, visibility: effective),
                      context.i18n(TranslationKey.copyEndpoint),
                    ),
                    copyKey: const ValueKey('copy-overview-endpoint'),
                  ),
                  SelectableText(
                    NetSightCopyUtils.endpoint(call, visibility: effective),
                  ),
                ],
              ),
              CallListRow(
                name: context.i18n(TranslationKey.callOverviewStarted),
                value: call.request?.time.toString(),
              ),
              CallListRow(
                name: context.i18n(TranslationKey.callOverviewFinished),
                value: call.response?.time.toString(),
              ),
              CallListRow(
                name: context.i18n(TranslationKey.callOverviewDuration),
                value: ConversionUtils.formatTime(call.duration),
              ),
              CallListRow(
                name: context.i18n(TranslationKey.callOverviewBytesSent),
                value: ConversionUtils.formatBytes(call.request?.size ?? 0),
              ),
              CallListRow(
                name: context.i18n(TranslationKey.callOverviewBytesReceived),
                value: ConversionUtils.formatBytes(call.response?.size ?? 0),
              ),
              if (_hidden(NetSightVisibilitySection.hideClient))
                CallHiddenRow(
                  name: context.i18n(TranslationKey.callOverviewClient),
                )
              else
                CallListRow(
                  name: context.i18n(TranslationKey.callOverviewClient),
                  value: call.client,
                ),
              CallListRow(
                name: context.i18n(TranslationKey.callOverviewSecure),
                value: call.secure.toString(),
              ),
              if (_hidden(NetSightVisibilitySection.hideTag))
                CallHiddenRow(
                  name: context.i18n(TranslationKey.callOverviewTag),
                )
              else if (call.tag != null)
                CallListRow(
                  name: context.i18n(TranslationKey.callOverviewTag),
                  value: call.tag!,
                ),
              if (call.isDuplicate)
                CallListRow(
                  name: context.i18n(TranslationKey.callOverviewDuplicate),
                  value: context.i18n(TranslationKey.callsListYes),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
