import 'package:collection/collection.dart';
import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/model/netsight_details_view.dart';
import 'package:netsight/src/utils/conversion_utils.dart';
import 'package:netsight/src/ui/call_details/widget/call_details_view_toggle.dart';
import 'package:netsight/src/ui/call_details/widget/call_fields_search.dart';
import 'package:netsight/src/ui/call_details/widget/call_hidden_row.dart';
import 'package:netsight/src/ui/call_details/widget/call_section_header.dart';
import 'package:netsight/src/ui/call_details/widget/call_simple_body.dart';
import 'package:netsight/src/ui/call_details/widget/simple_body_formatter.dart';
import 'package:netsight/src/model/netsight_cookie.dart';
import 'package:netsight/src/model/netsight_form_data_file.dart';
import 'package:netsight/src/model/netsight_form_data_field.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_copy_helper.dart';
import 'package:netsight/src/utils/netsight_copy_utils.dart';
import 'package:netsight/src/utils/netsight_parser.dart';
import 'package:netsight/src/ui/common/scroll_behavior.dart';
import 'package:netsight/src/ui/common/json_viewer.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Screen which displays information about call request: content, transfer,
/// headers.
class CallRequestScreen extends StatefulWidget {
  final NetSightHttpCall call;
  final NetSightVisibilityController? visibility;

  /// Shared Simple/Detail presentation. When null the screen manages its own
  /// state, seeded from [initialDetailsView] (Simple by default).
  final ValueNotifier<NetSightDetailsView>? detailsView;
  final NetSightDetailsView initialDetailsView;

  const CallRequestScreen({
    super.key,
    required this.call,
    this.visibility,
    this.detailsView,
    this.initialDetailsView = NetSightDetailsView.simple,
  });

  @override
  State<CallRequestScreen> createState() => _CallRequestScreenState();
}

class _CallRequestScreenState extends State<CallRequestScreen>
    with AutomaticKeepAliveClientMixin {
  NetSightHttpCall get call => widget.call;

  @override
  bool get wantKeepAlive => true;

  ValueNotifier<NetSightDetailsView>? _ownDetailsView;

  NetSightDetailsView get _detailsView =>
      widget.detailsView?.value ??
      (_ownDetailsView ??= ValueNotifier(widget.initialDetailsView)).value;

  @override
  void initState() {
    super.initState();
    if (widget.detailsView == null) {
      _ownDetailsView = ValueNotifier(widget.initialDetailsView);
    }
    widget.detailsView?.addListener(_onSharedViewChanged);
  }

  @override
  void didUpdateWidget(CallRequestScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.detailsView != widget.detailsView) {
      oldWidget.detailsView?.removeListener(_onSharedViewChanged);
      widget.detailsView?.addListener(_onSharedViewChanged);
      if (widget.detailsView == null && _ownDetailsView == null) {
        _ownDetailsView = ValueNotifier(widget.initialDetailsView);
      }
    }
  }

  void _onSharedViewChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  // Memoized Simple text. Recomputed only when the fingerprint below changes
  // (call, body/query/form content, or effective visibility) — never on
  // search keystrokes, mode toggles or unrelated parent rebuilds. Large
  // bodies are formatted once via compute (the body kind is classified in
  // the same isolate); small bodies synchronously.
  late final FormattedBodyMemo<String> _simpleMemo = FormattedBodyMemo(
    onChanged: _onMemoChanged,
  );

  // Memoized Detail body text (pretty-printed body only), same strategy.
  late final FormattedBodyMemo<dynamic> _detailMemo = FormattedBodyMemo(
    onChanged: _onMemoChanged,
  );

  void _onMemoChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  static const DeepCollectionEquality _deepEquality = DeepCollectionEquality();

  /// Content-based hash of everything the Simple text is derived from.
  ///
  /// Query parameters and form entries are hashed by content: `MapEntry`
  /// (and the form data holders) hash by identity, which would make the
  /// memo miss on every build.
  int get _requestContentHash {
    final request = call.request;
    return Object.hash(
      request?.body,
      _deepEquality.hash(request?.queryParameters),
      Object.hashAll([
        for (final field in request?.formDataFields ?? const [])
          Object.hash(field.name, field.value),
      ]),
      Object.hashAll([
        for (final file in request?.formDataFiles ?? const [])
          Object.hash(file.fileName, file.contentType, file.length),
      ]),
    );
  }

  void _resolveSimpleText(NetSightVisibilityConfig effective) {
    _simpleMemo.resolve(
      fingerprint: (_requestContentHash, effective),
      input: () =>
          NetSightCopyUtils.simpleRequestRawText(call, visibility: effective),
      format: formatSimpleBody,
      needsAsync: simpleTextNeedsAsyncFormatting,
    );
  }

  void _resolveDetailBody(bool hideBody) {
    _detailMemo.resolve(
      fingerprint: (call.request?.body.hashCode, hideBody),
      input: () => hideBody ? '' : call.request?.body,
      format: formatDetailBody,
      needsAsync: bodyNeedsAsyncFormatting,
    );
  }

  @override
  void dispose() {
    widget.detailsView?.removeListener(_onSharedViewChanged);
    _ownDetailsView?.dispose();
    _simpleMemo.dispose();
    _detailMemo.dispose();
    super.dispose();
  }

  void _setDetailsView(NetSightDetailsView view) {
    if (widget.detailsView != null) {
      widget.detailsView!.value = view;
    } else {
      setState(() => _ownDetailsView?.value = view);
    }
  }

  bool _hidden(NetSightVisibilitySection section) =>
      widget.visibility?.isHidden(section) ?? false;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final effective =
        widget.visibility?.effective ?? const NetSightVisibilityConfig();

    if (_detailsView == NetSightDetailsView.simple) {
      return _buildSimpleRequest(context, effective);
    }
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

    final startedLabel = context.i18n(TranslationKey.callRequestStarted);
    final bytesLabel = context.i18n(TranslationKey.callRequestBytesSent);
    final contentTypeLabel = context.i18n(
      TranslationKey.callRequestContentType,
    );
    final startedText = call.request?.time.toString() ?? '';
    final bytesText = ConversionUtils.formatBytes(call.request?.size ?? 0);
    final contentType = NetSightParser.getContentType(
      context: context,
      headers: call.request?.headers,
    );
    final isJson =
        contentType != null && contentType.toLowerCase().contains('json');
    _resolveDetailBody(hideBody);
    final bodyText = hideBody ? '' : _detailMemo.text;

    final fields = <CallSearchField>[
      CallSearchField('request-started-label', startedLabel),
      CallSearchField('request-started-value', startedText),
      CallSearchField('request-bytes-label', bytesLabel),
      CallSearchField('request-bytes-value', bytesText),
    ];
    if (!hideHeaders) {
      fields.add(
        CallSearchField('request-content-type-label', contentTypeLabel),
      );
      fields.add(
        CallSearchField('request-content-type-value', contentType ?? ''),
      );
    }
    if (!hideBody) {
      fields.add(CallSearchField('request-body', bodyText));
    }
    final formDataFields = hideFormData
        ? const <NetSightFormDataField>[]
        : call.request?.formDataFields ?? const <NetSightFormDataField>[];
    final formDataFiles = hideFormData
        ? const <NetSightFormDataFile>[]
        : call.request?.formDataFiles ?? const <NetSightFormDataFile>[];
    for (var i = 0; i < formDataFields.length; i++) {
      fields.add(
        CallSearchField('request-form-name-$i', formDataFields[i].name),
      );
      fields.add(
        CallSearchField('request-form-value-$i', formDataFields[i].value),
      );
    }
    for (var i = 0; i < formDataFiles.length; i++) {
      fields.add(
        CallSearchField(
          'request-form-file-$i',
          formDataFiles[i].fileName ?? '',
        ),
      );
      fields.add(
        CallSearchField(
          'request-form-file-detail-$i',
          '${formDataFiles[i].contentType} / ${formDataFiles[i].length} B',
        ),
      );
    }
    final cookies = hideCookies
        ? const <NetSightCookie>[]
        : call.request?.cookies ?? const <NetSightCookie>[];
    for (var i = 0; i < cookies.length; i++) {
      fields.add(CallSearchField('request-cookie-name-$i', cookies[i].name));
      fields.add(CallSearchField('request-cookie-value-$i', cookies[i].value));
    }
    final headers = hideHeaders
        ? const <String, String>{}
        : call.request?.headers ?? const <String, String>{};
    var headerIndex = 0;
    for (final entry in headers.entries) {
      fields.add(
        CallSearchField('request-header-name-$headerIndex', entry.key),
      );
      fields.add(
        CallSearchField('request-header-value-$headerIndex', entry.value),
      );
      headerIndex++;
    }
    final queryParameters = hideQueryParameters
        ? const <String, dynamic>{}
        : call.request?.queryParameters ?? const <String, dynamic>{};
    var queryIndex = 0;
    for (final entry in queryParameters.entries) {
      fields.add(CallSearchField('request-query-name-$queryIndex', entry.key));
      fields.add(
        CallSearchField(
          'request-query-value-$queryIndex',
          entry.value.toString(),
        ),
      );
      queryIndex++;
    }

    return Container(
      padding: const EdgeInsets.all(6),
      child: CallFieldsSearch(
        fields: fields,
        searchKey: const ValueKey('search-request-fields'),
        countKey: const ValueKey('request-search-count'),
        builder: (context, search) {
          Widget row(
            String label,
            String labelId, {
            String? value,
            String? valueId,
          }) {
            return CallSearchRow(
              scope: search,
              label: label,
              labelId: labelId,
              value: value,
              valueId: valueId,
            );
          }

          final rows = <Widget>[
            row(
              startedLabel,
              'request-started-label',
              value: startedText,
              valueId: 'request-started-value',
            ),
            row(
              bytesLabel,
              'request-bytes-label',
              value: bytesText,
              valueId: 'request-bytes-value',
            ),
          ];

          if (!hideHeaders) {
            rows.add(
              row(
                contentTypeLabel,
                'request-content-type-label',
                value: contentType,
                valueId: 'request-content-type-value',
              ),
            );
          }

          if (hideBody) {
            rows.add(
              CallHiddenRow(name: context.i18n(TranslationKey.callRequestBody)),
            );
          } else {
            final bodyLabel = context.i18n(TranslationKey.callRequestBody);
            final Widget bodyContent;
            if (search.isActive) {
              bodyContent = Opacity(
                opacity: search.hasMatch('request-body') ? 1.0 : 0.35,
                child: search.highlightSelectable(
                  bodyText,
                  fieldId: 'request-body',
                ),
              );
            } else if ((isJson ||
                    NetSightParser.isJsonBody(call.request?.body)) &&
                call.request?.body != null &&
                call.request?.body is! Stream) {
              bodyContent = Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: JsonViewer(call.request?.body),
              );
            } else if (_detailMemo.isFormatting) {
              bodyContent = const CallBodyFormattingIndicator();
            } else {
              bodyContent = SelectableText(
                bodyDisplayText(context, call.request?.body, bodyText),
              );
            }
            rows.add(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CallSectionHeader(
                    label: bodyLabel,
                    onCopy: () =>
                        NetSightCopyHelper.copy(context, bodyText, bodyLabel),
                    copyKey: const ValueKey('copy-request-body'),
                  ),
                  const SizedBox(height: 4),
                  bodyContent,
                ],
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
            final formDataText = NetSightCopyUtils.requestFormData(
              call,
              visibility: effective,
            );
            if (formDataFields.isNotEmpty) {
              final label = context.i18n(
                TranslationKey.callRequestFormDataFields,
              );
              rows.add(
                CallSectionHeader(
                  label: label,
                  onCopy: () =>
                      NetSightCopyHelper.copy(context, formDataText, label),
                  copyKey: const ValueKey('copy-request-form-data'),
                ),
              );
              for (var i = 0; i < formDataFields.length; i++) {
                rows.add(
                  row(
                    '   • ${formDataFields[i].name}:',
                    'request-form-name-$i',
                    value: formDataFields[i].value,
                    valueId: 'request-form-value-$i',
                  ),
                );
              }
            }
            if (formDataFiles.isNotEmpty) {
              final label = context.i18n(
                TranslationKey.callRequestFormDataFiles,
              );
              rows.add(
                CallSectionHeader(
                  label: label,
                  onCopy: () =>
                      NetSightCopyHelper.copy(context, formDataText, label),
                  copyKey: const ValueKey('copy-request-form-data-files'),
                ),
              );
              for (var i = 0; i < formDataFiles.length; i++) {
                rows.add(
                  row(
                    '   • ${formDataFiles[i].fileName}:',
                    'request-form-file-$i',
                    value:
                        '${formDataFiles[i].contentType} / '
                        '${formDataFiles[i].length} B',
                    valueId: 'request-form-file-detail-$i',
                  ),
                );
              }
            }
          }

          if (hideCookies) {
            rows.add(
              CallHiddenRow(
                name: context.i18n(TranslationKey.callRequestCookies),
              ),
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
                onCopy: () =>
                    NetSightCopyHelper.copy(context, cookiesText, label),
                copyKey: const ValueKey('copy-request-cookies'),
              ),
            );
            for (var i = 0; i < cookies.length; i++) {
              rows.add(
                row(
                  '   • ${cookies[i].name}:',
                  'request-cookie-name-$i',
                  value: cookies[i].value,
                  valueId: 'request-cookie-value-$i',
                ),
              );
            }
          }

          if (hideHeaders) {
            rows.add(
              CallHiddenRow(
                name: context.i18n(TranslationKey.callRequestHeaders),
              ),
            );
          } else {
            final headersContent = headers.isEmpty
                ? context.i18n(TranslationKey.callRequestHeadersEmpty)
                : null;
            final label = context.i18n(TranslationKey.callRequestHeaders);
            final headersText = NetSightCopyUtils.requestHeaders(
              call,
              visibility: effective,
            );
            rows.add(
              CallSectionHeader(
                label: label,
                onCopy: () =>
                    NetSightCopyHelper.copy(context, headersText, label),
                copyKey: const ValueKey('copy-request-headers'),
              ),
            );
            if (headersContent != null) {
              rows.add(Text(headersContent));
            }
            var index = 0;
            for (final entry in headers.entries) {
              rows.add(
                row(
                  '   • ${entry.key}:',
                  'request-header-name-$index',
                  value: entry.value,
                  valueId: 'request-header-value-$index',
                ),
              );
              index++;
            }
          }

          if (hideQueryParameters) {
            rows.add(
              CallHiddenRow(
                name: context.i18n(TranslationKey.callRequestQueryParameters),
              ),
            );
          } else {
            final paramsContent = queryParameters.isEmpty
                ? context.i18n(TranslationKey.callRequestQueryParametersEmpty)
                : null;
            final label = context.i18n(
              TranslationKey.callRequestQueryParameters,
            );
            final paramsText = NetSightCopyUtils.requestQueryParameters(
              call,
              visibility: effective,
            );
            rows.add(
              CallSectionHeader(
                label: label,
                onCopy: () =>
                    NetSightCopyHelper.copy(context, paramsText, label),
                copyKey: const ValueKey('copy-request-query-params'),
              ),
            );
            if (paramsContent != null) {
              rows.add(Text(paramsContent));
            }
            var index = 0;
            for (final entry in queryParameters.entries) {
              rows.add(
                row(
                  '   • ${entry.key}:',
                  'request-query-name-$index',
                  value: entry.value.toString(),
                  valueId: 'request-query-value-$index',
                ),
              );
              index++;
            }
          }
          rows.add(const SizedBox(height: 64));

          return ScrollConfiguration(
            behavior: CustomScrollBehavior(),
            child: SelectionArea(child: ListView(children: rows)),
          );
        },
      ),
    );
  }

  Widget _buildSimpleRequest(
    BuildContext context,
    NetSightVisibilityConfig effective,
  ) {
    _resolveSimpleText(effective);
    final hideBody = _hidden(NetSightVisibilitySection.hideRequestBody);
    final simpleText = _simpleMemo.text;
    final bodyKind = _simpleMemo.kind;
    final simpleFormatting = _simpleMemo.isFormatting;
    // Hidden body with nothing else to show (no query/form fallback) shows
    // the Hidden row and disables copy, mirroring the Detail view.
    final bool showHidden = hideBody && simpleText.isEmpty;
    final copyEnabled =
        !showHidden && !simpleFormatting && simpleText.isNotEmpty;
    final copyLabel = context.i18n(
      bodyKind == NetSightSimpleBodyKind.json
          ? TranslationKey.copyJson
          : TranslationKey.copyBody,
    );
    final summary = _requestSummary(effective);

    return Container(
      padding: const EdgeInsets.all(6),
      child: CallFieldsSearch(
        fields: [
          CallSearchField('request-simple-method', call.method),
          CallSearchField('request-simple-endpoint', summary),
          if (!hideBody && !showHidden && simpleText.isNotEmpty)
            CallSearchField('request-body', simpleText),
        ],
        searchKey: const ValueKey('search-request-fields'),
        countKey: const ValueKey('request-search-count'),
        builder: (context, search) {
          final Widget bodySliver;
          if (showHidden) {
            bodySliver = SliverToBoxAdapter(
              child: CallHiddenRow(
                name: context.i18n(TranslationKey.callRequestBody),
              ),
            );
          } else if (bodyKind == NetSightSimpleBodyKind.none &&
              !simpleFormatting) {
            bodySliver = SliverToBoxAdapter(
              child: Text(
                context.i18n(TranslationKey.detailsNoBody),
                style: const TextStyle(
                  color: NetSightAppTheme.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),
            );
          } else {
            // JSON, plain text and form-data fallback text all render the
            // memoized Simple text itself so search highlight and copy stay
            // consistent with the response tab.
            bodySliver = CallSimpleBody(
              text: simpleText,
              fieldId: 'request-body',
              scope: search,
              isFormatting: simpleFormatting,
              isJson: bodyKind == NetSightSimpleBodyKind.json,
            );
          }

          return ScrollConfiguration(
            behavior: CustomScrollBehavior(),
            child: SelectionArea(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CallDetailsViewToggle(
                              value: _detailsView,
                              onChanged: _setDetailsView,
                            ),
                            const Spacer(),
                            IconButton(
                              key: const ValueKey('copy-simple-request'),
                              icon: const Icon(Icons.copy),
                              tooltip: copyLabel,
                              onPressed: copyEnabled
                                  ? () => NetSightCopyHelper.copy(
                                      context,
                                      simpleText,
                                      copyLabel,
                                    )
                                  : null,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          summary,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  bodySliver,
                  const SliverToBoxAdapter(child: SizedBox(height: 64)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _requestSummary(NetSightVisibilityConfig effective) {
    final endpoint = NetSightCopyUtils.endpoint(call, visibility: effective);
    final method = call.method.trim();
    if (method.isEmpty) {
      return endpoint;
    }
    if (endpoint.isEmpty) {
      return method;
    }
    return '$method  $endpoint';
  }
}
