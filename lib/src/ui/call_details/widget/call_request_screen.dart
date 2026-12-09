import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/utils/conversion_utils.dart';
import 'package:netsight/src/ui/call_details/widget/call_hidden_row.dart';
import 'package:netsight/src/model/netsight_form_data_file.dart';
import 'package:netsight/src/model/netsight_form_data_field.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/call_details/widget/call_list_row.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/utils/netsight_parser.dart';
import 'package:netsight/src/ui/common/scroll_behavior.dart';
import 'package:netsight/src/ui/common/json_viewer.dart';
import 'package:material_ui/material_ui.dart';

/// Screen which displays information about call request: content, transfer,
/// headers.
class CallRequestScreen extends StatelessWidget {
  final NetSightHttpCall call;
  final NetSightVisibilityController? visibility;

  const CallRequestScreen({super.key, required this.call, this.visibility});

  bool _hidden(NetSightVisibilitySection section) =>
      visibility?.isHidden(section) ?? false;

  @override
  Widget build(BuildContext context) {
    final bool hideHeaders = _hidden(
      NetSightVisibilitySection.hideRequestHeaders,
    );
    final bool hideBody = _hidden(NetSightVisibilitySection.hideRequestBody);
    final bool hideFormData = _hidden(
      NetSightVisibilitySection.hideRequestFormData,
    );
    final bool hideQueryParameters = _hidden(
      NetSightVisibilitySection.hideRequestQueryParameters,
    );

    final List<Widget> rows = [
      CallListRow(
        name: context.i18n(TranslationKey.callRequestStarted),
        value: call.request?.time.toString(),
      ),
      CallListRow(
        name: context.i18n(TranslationKey.callRequestBytesSent),
        value: ConversionUtils.formatBytes(call.request?.size ?? 0),
      ),
    ];

    final String? contentType = NetSightParser.getContentType(
      context: context,
      headers: call.request?.headers,
    );
    if (!hideHeaders) {
      rows.add(
        CallListRow(
          name: context.i18n(TranslationKey.callRequestContentType),
          value: contentType,
        ),
      );
    }
    final bool isJson =
        contentType != null && contentType.toLowerCase().contains('json');

    if (hideBody) {
      rows.add(
        CallHiddenRow(name: context.i18n(TranslationKey.callRequestBody)),
      );
    } else if (isJson &&
        call.request?.body != null &&
        call.request?.body is! Stream) {
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.i18n(TranslationKey.callRequestBody),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              JsonViewer(call.request?.body),
            ],
          ),
        ),
      );
    } else {
      rows.add(
        CallListRow(
          name: context.i18n(TranslationKey.callRequestBody),
          value: _getBodyContent(context: context),
        ),
      );
    }

    if (hideFormData) {
      rows.add(
        CallHiddenRow(
          name: context.i18n(TranslationKey.callRequestFormDataFields),
        ),
      );
    } else {
      final List<NetSightFormDataField>? formDataFields =
          call.request?.formDataFields;
      if (formDataFields?.isNotEmpty ?? false) {
        rows.add(
          CallListRow(
            name: context.i18n(TranslationKey.callRequestFormDataFields),
            value: '',
          ),
        );
        rows.addAll([
          for (final NetSightFormDataField field in formDataFields!)
            CallListRow(name: '   • ${field.name}:', value: field.value),
        ]);
      }

      final List<NetSightFormDataFile>? formDataFiles =
          call.request?.formDataFiles;
      if (formDataFiles?.isNotEmpty ?? false) {
        rows.add(
          CallListRow(
            name: context.i18n(TranslationKey.callRequestFormDataFiles),
            value: '',
          ),
        );
        rows.addAll([
          for (final NetSightFormDataFile file in formDataFiles!)
            CallListRow(
              name: '   • ${file.fileName}:',
              value: '${file.contentType} / ${file.length} B',
            ),
        ]);
      }
    }

    if (hideHeaders) {
      rows.add(
        CallHiddenRow(name: context.i18n(TranslationKey.callRequestHeaders)),
      );
    } else {
      final Map<String, dynamic>? headers = call.request?.headers;
      final String headersContent = headers?.isEmpty ?? true
          ? context.i18n(TranslationKey.callRequestHeadersEmpty)
          : '';
      rows.add(
        CallListRow(
          name: context.i18n(TranslationKey.callRequestHeaders),
          value: headersContent,
        ),
      );
      rows.addAll([
        for (final MapEntry<String, dynamic> header in headers?.entries ?? [])
          CallListRow(
            name: '   • ${header.key}:',
            value: header.value.toString(),
          ),
      ]);
    }

    if (hideQueryParameters) {
      rows.add(
        CallHiddenRow(
          name: context.i18n(TranslationKey.callRequestQueryParameters),
        ),
      );
    } else {
      final Map<String, dynamic>? queryParameters =
          call.request?.queryParameters;
      final String queryParametersContent = queryParameters?.isEmpty ?? true
          ? context.i18n(TranslationKey.callRequestQueryParametersEmpty)
          : '';
      rows.add(
        CallListRow(
          name: context.i18n(TranslationKey.callRequestQueryParameters),
          value: queryParametersContent,
        ),
      );
      rows.addAll([
        for (final MapEntry<String, dynamic> queryParam
            in queryParameters?.entries ?? [])
          CallListRow(
            name: '   • ${queryParam.key}:',
            value: queryParam.value.toString(),
          ),
      ]);
    }
    rows.add(const SizedBox(height: 64));

    return Container(
      padding: const EdgeInsets.all(6),
      child: ScrollConfiguration(
        behavior: CustomScrollBehavior(),
        child: SelectionArea(child: ListView(children: rows)),
      ),
    );
  }

  /// Returns body content formatted.
  String _getBodyContent({required BuildContext context}) {
    final dynamic body = call.request?.body;
    return body != null
        ? NetSightParser.formatBody(
            context: context,
            body: body,
            contentType: NetSightParser.getContentType(
              context: context,
              headers: call.request?.headers,
            ),
          )
        : context.i18n(TranslationKey.callRequestBodyEmpty);
  }
}
