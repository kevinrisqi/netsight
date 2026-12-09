import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/utils/conversion_utils.dart';
import 'package:netsight/src/ui/call_details/widget/call_body_search.dart';
import 'package:netsight/src/ui/call_details/widget/call_hidden_row.dart';
import 'package:netsight/src/ui/call_details/widget/call_section_header.dart';
import 'package:netsight/src/model/netsight_form_data_file.dart';
import 'package:netsight/src/model/netsight_form_data_field.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/call_details/widget/call_list_row.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_copy_helper.dart';
import 'package:netsight/src/utils/netsight_copy_utils.dart';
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
    final effective = visibility?.effective ?? const NetSightVisibilityConfig();
    final bool hideHeaders = _hidden(
      NetSightVisibilitySection.hideRequestHeaders,
    );
    final bool hideCookies = _hidden(
      NetSightVisibilitySection.hideRequestCookies,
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
    } else {
      final bodyLabel = context.i18n(TranslationKey.callRequestBody);
      final bodyText = NetSightCopyUtils.requestBody(
        call,
        visibility: effective,
      );
      rows.add(
        CallBodySearch(
          label: bodyLabel,
          text: bodyText,
          onCopy: () => NetSightCopyHelper.copy(context, bodyText, bodyLabel),
          copyKey: const ValueKey('copy-request-body'),
          searchKey: const ValueKey('search-request-body'),
          countKey: const ValueKey('request-body-search-count'),
          child:
              isJson &&
                  call.request?.body != null &&
                  call.request?.body is! Stream
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: JsonViewer(call.request?.body),
                )
              : SelectableText(_getBodyContent(context: context)),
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
      final String formDataText = NetSightCopyUtils.requestFormData(
        call,
        visibility: effective,
      );
      final List<NetSightFormDataField>? formDataFields =
          call.request?.formDataFields;
      if (formDataFields?.isNotEmpty ?? false) {
        final label = context.i18n(TranslationKey.callRequestFormDataFields);
        rows.add(
          CallSectionHeader(
            label: label,
            onCopy: () => NetSightCopyHelper.copy(context, formDataText, label),
            copyKey: const ValueKey('copy-request-form-data'),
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
        final label = context.i18n(TranslationKey.callRequestFormDataFiles);
        rows.add(
          CallSectionHeader(
            label: label,
            onCopy: () => NetSightCopyHelper.copy(context, formDataText, label),
            copyKey: const ValueKey('copy-request-form-data-files'),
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

    if (hideCookies) {
      rows.add(
        CallHiddenRow(name: context.i18n(TranslationKey.callRequestCookies)),
      );
    } else {
      final label = context.i18n(TranslationKey.callRequestCookies);
      final cookiesText = NetSightCopyUtils.requestCookies(
        call,
        visibility: effective,
      );
      rows.add(
        CallSectionHeader(
          label: label,
          onCopy: () => NetSightCopyHelper.copy(context, cookiesText, label),
          copyKey: const ValueKey('copy-request-cookies'),
        ),
      );
      rows.addAll([
        for (final cookie in call.request?.cookies ?? [])
          CallListRow(name: '   • ${cookie.name}:', value: cookie.value),
      ]);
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
      final label = context.i18n(TranslationKey.callRequestHeaders);
      final headersText = NetSightCopyUtils.requestHeaders(
        call,
        visibility: effective,
      );
      rows.add(
        CallSectionHeader(
          label: label,
          onCopy: () => NetSightCopyHelper.copy(context, headersText, label),
          copyKey: const ValueKey('copy-request-headers'),
        ),
      );
      if (headersContent.isNotEmpty) {
        rows.add(Text(headersContent));
      }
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
      final label = context.i18n(TranslationKey.callRequestQueryParameters);
      final paramsText = NetSightCopyUtils.requestQueryParameters(
        call,
        visibility: effective,
      );
      rows.add(
        CallSectionHeader(
          label: label,
          onCopy: () => NetSightCopyHelper.copy(context, paramsText, label),
          copyKey: const ValueKey('copy-request-query-params'),
        ),
      );
      if (queryParametersContent.isNotEmpty) {
        rows.add(Text(queryParametersContent));
      }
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
