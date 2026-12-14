import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/model/netsight_details_view.dart';
import 'package:netsight/src/utils/conversion_utils.dart';
import 'package:netsight/src/ui/call_details/widget/call_details_view_toggle.dart';
import 'package:netsight/src/ui/call_details/widget/call_fields_search.dart';
import 'package:netsight/src/ui/call_details/widget/call_hidden_row.dart';
import 'package:netsight/src/ui/call_details/widget/call_section_header.dart';
import 'package:netsight/src/ui/call_details/widget/call_simple_body.dart';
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
import 'package:flutter/foundation.dart';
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

class _CallRequestScreenState extends State<CallRequestScreen> {
  NetSightHttpCall get call => widget.call;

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
  // search keystrokes or mode toggles. Large bodies are formatted once via
  // compute; small bodies synchronously.
  String? _simpleText;
  NetSightSimpleBodyKind _simpleKind = NetSightSimpleBodyKind.none;
  bool _simpleFormatting = false;
  int _simpleGeneration = 0;
  (int, NetSightVisibilityConfig)? _simpleFingerprint;

  int get _requestContentHash => Object.hash(
    call.request?.body,
    Object.hashAll(call.request?.queryParameters.entries ?? const []),
    Object.hashAll(call.request?.formDataFields ?? const []),
    Object.hashAll(call.request?.formDataFiles ?? const []),
  );

  (int, NetSightVisibilityConfig) _fingerprintFor(
    NetSightVisibilityConfig effective,
  ) => (_requestContentHash, effective);

  void _resolveSimpleText(NetSightVisibilityConfig effective) {
    final fingerprint = _fingerprintFor(effective);
    if (_simpleText != null && _simpleFingerprint == fingerprint) {
      return;
    }
    _simpleFingerprint = fingerprint;
    final raw = NetSightCopyUtils.simpleRequestRawText(
      call,
      visibility: effective,
    );
    final generation = ++_simpleGeneration;
    if (!simpleTextNeedsAsyncFormatting(raw)) {
      _simpleText = prettyPrintSimpleText(raw);
      _simpleKind = NetSightCopyUtils.simpleBodyKindForText(_simpleText!);
      _simpleFormatting = false;
      return;
    }
    _simpleText = null;
    _simpleKind = NetSightSimpleBodyKind.none;
    _simpleFormatting = true;
    compute(prettyPrintSimpleText, raw)
        .then((formatted) {
          if (!mounted || generation != _simpleGeneration) {
            return;
          }
          setState(() {
            _simpleText = formatted;
            _simpleKind = NetSightCopyUtils.simpleBodyKindForText(formatted);
            _simpleFormatting = false;
          });
        })
        .catchError((Object _) {
          if (!mounted || generation != _simpleGeneration) {
            return;
          }
          setState(() {
            _simpleText = raw;
            _simpleKind = NetSightCopyUtils.simpleBodyKindForText(raw);
            _simpleFormatting = false;
          });
        });
  }

  @override
  void dispose() {
    widget.detailsView?.removeListener(_onSharedViewChanged);
    _ownDetailsView?.dispose();
    _simpleGeneration++;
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
    final bodyText = hideBody
        ? ''
        : NetSightCopyUtils.requestBody(call, visibility: effective);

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
            } else {
              bodyContent = SelectableText(_getBodyContent(context: context));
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
    final simpleText = _simpleText ?? '';
    final bodyKind = _simpleKind;
    // Hidden body with nothing else to show (no query/form fallback) shows
    // the Hidden row and disables copy, mirroring the Detail view.
    final bool showHidden = hideBody && simpleText.isEmpty;
    final copyEnabled =
        !showHidden && !_simpleFormatting && simpleText.isNotEmpty;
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
              !_simpleFormatting) {
            bodySliver = SliverToBoxAdapter(
              child: Text(
                context.i18n(TranslationKey.detailsNoBody),
                style: const TextStyle(
                  color: NetSightAppTheme.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),
            );
          } else if (bodyKind == NetSightSimpleBodyKind.json ||
              _simpleFormatting) {
            bodySliver = CallSimpleBody(
              text: simpleText,
              fieldId: 'request-body',
              scope: search,
              isFormatting: _simpleFormatting,
              isJson: bodyKind == NetSightSimpleBodyKind.json,
            );
          } else {
            // Non-JSON text body: fall back to the existing body rendering.
            bodySliver = SliverToBoxAdapter(
              child: SelectableText(_getBodyContent(context: context)),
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
                              tooltip: context.i18n(TranslationKey.copyJson),
                              onPressed: copyEnabled
                                  ? () => NetSightCopyHelper.copy(
                                      context,
                                      simpleText,
                                      context.i18n(TranslationKey.copyJson),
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
