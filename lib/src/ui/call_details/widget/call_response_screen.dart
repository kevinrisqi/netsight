import 'dart:typed_data';

import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/model/netsight_details_view.dart';
import 'package:netsight/src/utils/conversion_utils.dart';
import 'package:netsight/src/ui/call_details/widget/call_details_view_toggle.dart';
import 'package:netsight/src/ui/call_details/widget/call_simple_body.dart';
import 'package:netsight/src/ui/call_details/widget/simple_body_formatter.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/ui/call_details/widget/call_fields_search.dart';
import 'package:netsight/src/ui/call_details/widget/call_hidden_row.dart';
import 'package:netsight/src/ui/call_details/widget/call_section_header.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_copy_helper.dart';
import 'package:netsight/src/utils/netsight_copy_utils.dart';
import 'package:netsight/src/utils/netsight_parser.dart';
import 'package:netsight/src/ui/common/scroll_behavior.dart';
import 'package:netsight/src/ui/common/json_viewer.dart';
import 'package:netsight/src/ui/common/xml_viewer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Screen which displays information about HTTP call response.
class CallResponseScreen extends StatefulWidget {
  const CallResponseScreen({
    super.key,
    required this.call,
    this.visibility,
    this.detailsView,
    this.initialDetailsView = NetSightDetailsView.simple,
  });

  final NetSightHttpCall call;
  final NetSightVisibilityController? visibility;

  /// Shared Simple/Detail presentation. When null the screen manages its own
  /// state, seeded from [initialDetailsView] (Simple by default).
  final ValueNotifier<NetSightDetailsView>? detailsView;
  final NetSightDetailsView initialDetailsView;

  @override
  State<CallResponseScreen> createState() => _CallResponseScreenState();
}

class _CallResponseScreenState extends State<CallResponseScreen>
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
  void didUpdateWidget(CallResponseScreen oldWidget) {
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

  // Memoized pretty-printed body text, shared by the Simple and Detail
  // views. Recomputed only when the fingerprint changes (response content or
  // effective visibility) — never on search keystrokes, mode toggles or
  // unrelated parent rebuilds. Large bodies are formatted once via compute
  // (the body kind is classified in the same isolate); small bodies
  // synchronously.
  late final FormattedBodyMemo<String> _simpleMemo = FormattedBodyMemo(
    onChanged: _onMemoChanged,
  );
  bool _showLargeSimpleBody = false;

  void _onMemoChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  int get _responseContentHash =>
      Object.hash(call.response?.body, call.response?.status, call.duration);

  void _resolveSimpleText(NetSightVisibilityConfig effective) {
    _simpleMemo.resolve(
      fingerprint: (_responseContentHash, effective),
      input: () =>
          NetSightCopyUtils.simpleResponseRawText(call, visibility: effective),
      format: formatSimpleBody,
      needsAsync: simpleTextNeedsAsyncFormatting,
    );
  }

  @override
  void dispose() {
    widget.detailsView?.removeListener(_onSharedViewChanged);
    _ownDetailsView?.dispose();
    _simpleMemo.dispose();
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
    if (call.loading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            Text(context.i18n(TranslationKey.callResponseAwaiting)),
          ],
        ),
      );
    }

    final effective =
        widget.visibility?.effective ?? const NetSightVisibilityConfig();

    if (_detailsView == NetSightDetailsView.simple) {
      return _buildSimpleResponse(context, effective);
    }
    final hideHeaders = _hidden(NetSightVisibilitySection.hideResponseHeaders);
    final hideBody = _hidden(NetSightVisibilitySection.hideResponseBody);
    final hideStatus = _hidden(NetSightVisibilitySection.hideResponseStatus);
    final hideSize = _hidden(NetSightVisibilitySection.hideResponseSize);

    final receivedLabel = context.i18n(TranslationKey.callResponseReceived);
    final bytesLabel = context.i18n(TranslationKey.callResponseBytesReceived);
    final statusLabel = context.i18n(TranslationKey.callResponseStatus);
    final receivedText = call.response?.time.toString() ?? '';
    final bytesText = ConversionUtils.formatBytes(call.response?.size ?? 0);
    final statusCode = call.response?.status;
    final statusText = statusCode == -1
        ? context.i18n(TranslationKey.callResponseError)
        : '$statusCode';
    final headers = hideHeaders
        ? const <String, String>{}
        : call.response?.headers ?? const <String, String>{};
    final visibility = widget.visibility;
    _resolveSimpleText(effective);
    final bodyText = hideBody ? '' : _simpleMemo.text;

    final fields = <CallSearchField>[
      CallSearchField('response-received-label', receivedLabel),
      CallSearchField('response-received-value', receivedText),
    ];
    if (!hideSize) {
      fields.add(CallSearchField('response-bytes-label', bytesLabel));
      fields.add(CallSearchField('response-bytes-value', bytesText));
    }
    if (!hideStatus) {
      fields.add(CallSearchField('response-status-label', statusLabel));
      fields.add(CallSearchField('response-status-value', statusText));
    }
    var headerIndex = 0;
    for (final entry in headers.entries) {
      fields.add(
        CallSearchField('response-header-name-$headerIndex', entry.key),
      );
      fields.add(
        CallSearchField('response-header-value-$headerIndex', entry.value),
      );
      headerIndex++;
    }
    if (!hideBody) {
      fields.add(CallSearchField('response-body', bodyText));
    }

    return Container(
      padding: const EdgeInsets.all(6),
      child: CallFieldsSearch(
        fields: fields,
        searchKey: const ValueKey('search-response-fields'),
        countKey: const ValueKey('response-search-count'),
        builder: (context, scope) => ScrollConfiguration(
          behavior: CustomScrollBehavior(),
          child: SelectionArea(
            child: ListView(
              children: [
                CallDetailsViewToggle(
                  value: _detailsView,
                  onChanged: _setDetailsView,
                ),
                const SizedBox(height: 8),
                _GeneralDataColumn(
                  call: call,
                  visibility: visibility,
                  scope: scope,
                ),
                if (hideHeaders)
                  CallHiddenRow(
                    name: context.i18n(TranslationKey.callResponseHeaders),
                  )
                else
                  _HeaderDataColumn(
                    call: call,
                    visibility: visibility,
                    scope: scope,
                  ),
                if (hideBody)
                  CallHiddenRow(
                    name: context.i18n(TranslationKey.callResponseBody),
                  )
                else
                  _BodyDataColumn(
                    call: call,
                    visibility: visibility,
                    scope: scope,
                    bodyText: bodyText,
                    isFormatting: _simpleMemo.isFormatting,
                  ),
                const SizedBox(height: 64),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSimpleResponse(
    BuildContext context,
    NetSightVisibilityConfig effective,
  ) {
    _resolveSimpleText(effective);
    final hideBody = _hidden(NetSightVisibilitySection.hideResponseBody);
    final hideStatus = _hidden(NetSightVisibilitySection.hideResponseStatus);
    final hideSize = _hidden(NetSightVisibilitySection.hideResponseSize);
    final simpleText = _simpleMemo.text;
    final bodyKind = _simpleMemo.kind;
    final simpleFormatting = _simpleMemo.isFormatting;
    final bool showHidden = hideBody;
    final copyEnabled =
        !showHidden && !simpleFormatting && simpleText.isNotEmpty;
    final copyLabel = context.i18n(
      bodyKind == NetSightSimpleBodyKind.json
          ? TranslationKey.copyJson
          : TranslationKey.copyBody,
    );

    final status = call.response?.status;
    final statusText = status == null || status == -1
        ? context.i18n(TranslationKey.callResponseError)
        : '$status';
    final statusColor = _statusColor(context, status);
    final summaryParts = <String>[];
    if (!hideStatus && status != null) {
      summaryParts.add(
        status == -1
            ? context.i18n(TranslationKey.callResponseError)
            : '$status',
      );
    }
    summaryParts.add(ConversionUtils.formatTime(call.duration));
    if (!hideSize) {
      summaryParts.add(ConversionUtils.formatBytes(call.response?.size ?? 0));
    }
    final summary = summaryParts.join('  ·  ');

    final isJsonBody =
        bodyKind == NetSightSimpleBodyKind.json &&
        (_isJsonContentType(context) ||
            bodyLooksLikeText(call.response?.body));
    final isTextBody = bodyKind == NetSightSimpleBodyKind.text;
    final usesFallbackWidget =
        !showHidden &&
        bodyKind != NetSightSimpleBodyKind.none &&
        !isJsonBody &&
        !isTextBody;

    return Container(
      padding: const EdgeInsets.all(6),
      child: CallFieldsSearch(
        fields: [
          if (!hideStatus) CallSearchField('response-status-value', statusText),
          if (!hideSize)
            CallSearchField(
              'response-bytes-value',
              ConversionUtils.formatBytes(call.response?.size ?? 0),
            ),
          if (!showHidden && simpleText.isNotEmpty)
            CallSearchField('response-body', simpleText),
        ],
        searchKey: const ValueKey('search-response-fields'),
        countKey: const ValueKey('response-search-count'),
        builder: (context, scope) {
          final Widget bodySliver;
          if (showHidden) {
            bodySliver = SliverToBoxAdapter(
              child: CallHiddenRow(
                name: context.i18n(TranslationKey.callResponseBody),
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
          } else if (usesFallbackWidget) {
            bodySliver = SliverToBoxAdapter(
              child: _BodyDataColumn(
                call: call,
                visibility: widget.visibility,
                scope: scope,
                bodyText: simpleText,
                isFormatting: simpleFormatting,
              ),
            );
          } else if (isTextBody &&
              !_showLargeSimpleBody &&
              !scope.isActive &&
              simpleText.length > _BodyDataColumnState._largeOutputSize) {
            // Large non-JSON text is gated like in the Detail view; it is
            // then rendered in character-bounded chunks.
            bodySliver = SliverToBoxAdapter(
              child: _LargeBodyPrompt(
                length: simpleText.length,
                onShow: () => setState(() => _showLargeSimpleBody = true),
              ),
            );
          } else {
            bodySliver = CallSimpleBody(
              text: simpleText,
              fieldId: 'response-body',
              scope: scope,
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
                              key: const ValueKey('copy-simple-response'),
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
                        Row(
                          children: [
                            if (!hideStatus && status != null) ...[
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                summary,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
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

  Color _statusColor(BuildContext context, int? status) {
    if (status == null || status == -1 || status >= 500) {
      return NetSightAppTheme.red;
    }
    if (status >= 400) {
      return NetSightAppTheme.orange;
    }
    if (status >= 300) {
      return NetSightAppTheme.blue;
    }
    if (status >= 200) {
      return NetSightAppTheme.green;
    }
    return NetSightAppTheme.grey;
  }

  bool _isJsonContentType(BuildContext context) {
    final ct = NetSightParser.getContentType(
      context: context,
      headers: call.response?.headers,
    );
    return ct != null && ct.toLowerCase().contains('json');
  }
}

/// Column which displays general information like received time and bytes
/// count.
class _GeneralDataColumn extends StatelessWidget {
  final NetSightHttpCall call;
  final NetSightVisibilityController? visibility;
  final CallSearchScope scope;

  const _GeneralDataColumn({
    required this.call,
    required this.visibility,
    required this.scope,
  });

  bool _hidden(NetSightVisibilitySection section) =>
      visibility?.isHidden(section) ?? false;

  @override
  Widget build(BuildContext context) {
    final int? status = call.response?.status;
    final String statusText = status == -1
        ? context.i18n(TranslationKey.callResponseError)
        : '$status';

    return Column(
      children: [
        CallSearchRow(
          scope: scope,
          label: context.i18n(TranslationKey.callResponseReceived),
          labelId: 'response-received-label',
          value: call.response?.time.toString(),
          valueId: 'response-received-value',
        ),
        if (_hidden(NetSightVisibilitySection.hideResponseSize))
          CallHiddenRow(
            name: context.i18n(TranslationKey.callResponseBytesReceived),
          )
        else
          CallSearchRow(
            scope: scope,
            label: context.i18n(TranslationKey.callResponseBytesReceived),
            labelId: 'response-bytes-label',
            value: ConversionUtils.formatBytes(call.response?.size ?? 0),
            valueId: 'response-bytes-value',
          ),
        if (_hidden(NetSightVisibilitySection.hideResponseStatus))
          CallHiddenRow(name: context.i18n(TranslationKey.callResponseStatus))
        else
          CallSearchRow(
            scope: scope,
            label: context.i18n(TranslationKey.callResponseStatus),
            labelId: 'response-status-label',
            value: statusText,
            valueId: 'response-status-value',
          ),
      ],
    );
  }
}

/// Widget which renders column with headers of [call].
class _HeaderDataColumn extends StatelessWidget {
  final NetSightHttpCall call;
  final NetSightVisibilityController? visibility;
  final CallSearchScope scope;

  const _HeaderDataColumn({
    required this.call,
    required this.visibility,
    required this.scope,
  });

  @override
  Widget build(BuildContext context) {
    final Map<String, String>? headers = call.response?.headers;
    final headerEntries =
        headers?.entries.toList() ?? <MapEntry<String, String>>[];
    final String headersContent = headers?.isEmpty ?? true
        ? context.i18n(TranslationKey.callResponseHeadersEmpty)
        : '';
    final label = context.i18n(TranslationKey.callResponseHeaders);
    final headersText = NetSightCopyUtils.responseHeaders(
      call,
      visibility: visibility?.effective ?? const NetSightVisibilityConfig(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CallSectionHeader(
          label: label,
          onCopy: () => NetSightCopyHelper.copy(context, headersText, label),
          copyKey: const ValueKey('copy-response-headers'),
        ),
        if (headersContent.isNotEmpty) Text(headersContent),
        for (var i = 0; i < headerEntries.length; i++)
          CallSearchRow(
            scope: scope,
            label: '   • ${headerEntries[i].key}:',
            labelId: 'response-header-name-$i',
            value: headerEntries[i].value,
            valueId: 'response-header-value-$i',
          ),
      ],
    );
  }
}

/// Widget which renders column with body of [call].
class _BodyDataColumn extends StatefulWidget {
  const _BodyDataColumn({
    required this.call,
    required this.visibility,
    required this.scope,
    required this.bodyText,
    this.isFormatting = false,
  });

  final NetSightHttpCall call;
  final NetSightVisibilityController? visibility;
  final CallSearchScope scope;
  final String bodyText;

  /// True while [bodyText] is still being formatted off the UI thread.
  final bool isFormatting;

  @override
  State<_BodyDataColumn> createState() => _BodyDataColumnState();
}

class _BodyDataColumnState extends State<_BodyDataColumn> {
  static const String _imageContentType = 'image';
  static const String _videoContentType = 'video';
  static const String _jsonContentType = 'json';
  static const String _xmlContentType = 'xml';
  static const String _textContentType = 'text';
  static const String _binaryContentType = 'octet-stream';

  static const int _largeOutputSize = 100000;
  bool _showLargeBody = false;
  bool _showUnsupportedBody = false;

  NetSightHttpCall get call => widget.call;

  @override
  Widget build(BuildContext context) {
    final isImage = _isImageResponse();
    final isVideo = _isVideoResponse();
    final label = context.i18n(
      isImage
          ? TranslationKey.callResponseBodyImage
          : isVideo
          ? TranslationKey.callResponseBodyVideo
          : TranslationKey.callResponseBody,
    );
    final Widget bodyContent;
    if (widget.scope.isActive) {
      bodyContent = Opacity(
        opacity: widget.scope.hasMatch('response-body') ? 1.0 : 0.35,
        child: widget.scope.highlightSelectable(
          widget.bodyText,
          fieldId: 'response-body',
        ),
      );
    } else {
      bodyContent = _buildBodyWidget();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CallSectionHeader(
          label: label,
          onCopy: () =>
              NetSightCopyHelper.copy(context, widget.bodyText, label),
          copyKey: const ValueKey('copy-response-body'),
        ),
        const SizedBox(height: 4),
        bodyContent,
      ],
    );
  }

  Widget _buildBodyWidget() {
    if (_isImageResponse()) {
      return _ImageBody(call: call);
    } else if (_isVideoResponse()) {
      return _VideoBody(call: call);
    } else if (_isTextResponse()) {
      final textBody = _TextBody(
        call: call,
        bodyText: widget.bodyText,
        isFormatting: widget.isFormatting,
      );
      if (_isLargeResponseBody()) {
        return _LargeTextBody(
          showLargeBody: _showLargeBody,
          length: widget.bodyText.length,
          onShowLargeBodyPressed: onShowLargeBodyPressed,
          child: textBody,
        );
      } else {
        return textBody;
      }
    } else {
      return _UnknownBody(
        call: call,
        bodyText: widget.bodyText,
        showUnsupportedBody: _showUnsupportedBody,
        onShowUnsupportedBodyPressed: onShowUnsupportedBodyPressed,
      );
    }
  }

  /// Checks whether content type of response is image.
  ///
  /// SVG is deliberately excluded: `image/svg+xml` contains the word "image"
  /// but its payload is XML text. Flutter's image codecs can't decode it, so
  /// we let it fall through to the XML tree viewer instead.
  bool _isImageResponse() {
    final ct = _getContentTypeOfResponse()!.toLowerCase();
    return ct.contains(_imageContentType) && !ct.contains('svg');
  }

  /// Checks whether content type of response is video
  bool _isVideoResponse() {
    return _getContentTypeOfResponse()!.toLowerCase().contains(
      _videoContentType,
    );
  }

  /// Checks whether the response is text. The content-type header decides
  /// when it names a text type; otherwise (header missing, or an unhelpful
  /// one) the body itself is sniffed so JSON/plain text without a
  /// content-type is not reported as unsupported content.
  bool _isTextResponse() {
    final ct = _getContentTypeOfResponse()!.toLowerCase();

    if (ct.contains(_jsonContentType) ||
        ct.contains(_xmlContentType) ||
        ct.contains(_textContentType)) {
      return true;
    }
    if (ct.contains(_binaryContentType)) {
      return false;
    }
    return bodyLooksLikeText(call.response?.body);
  }

  /// Whether the response is JSON by header or by content.
  bool _isJsonResponse() {
    final ct = _getContentTypeOfResponse()!.toLowerCase();
    return ct.contains(_jsonContentType) ||
        NetSightParser.isJsonBody(call.response?.body);
  }

  /// Parses headers and returns content type of response. It may return null.
  String? _getContentTypeOfResponse() {
    return NetSightParser.getContentType(
      context: context,
      headers: call.response?.headers,
    );
  }

  /// Checks whether response body is large (more than [_largeOutputSize]).
  ///
  /// Decoded Maps/Lists are judged by element count, so the check never
  /// calls an expensive `toString()` on them.
  bool _isLargeResponseBody() {
    if (_isJsonResponse()) {
      return false; // JsonViewer handles large payloads efficiently
    }

    final dynamic body = call.response?.body;
    if (body is String) {
      return body.length > _largeOutputSize;
    }
    if (body is List) {
      return body.length > _largeOutputSize ~/ 4;
    }
    if (body is Map) {
      return body.length > _largeOutputSize ~/ 10;
    }

    return widget.bodyText.length > _largeOutputSize;
  }

  /// Called when show large body has been pressed.
  void onShowLargeBodyPressed() {
    setState(() {
      _showLargeBody = true;
    });
  }

  /// Called when show unsupported body has been pressed.
  void onShowUnsupportedBodyPressed() {
    setState(() {
      _showUnsupportedBody = true;
    });
  }
}

/// Widget which renders body as image.
///
/// Raw byte bodies are shown straight from memory. Otherwise the image is
/// fetched from the call URL, which can fail (the request headers shown by
/// NetSight may be redacted), so a failure shows a message instead of an
/// exception.
class _ImageBody extends StatefulWidget {
  const _ImageBody({required this.call});

  final NetSightHttpCall call;

  @override
  State<_ImageBody> createState() => _ImageBodyState();
}

class _ImageBodyState extends State<_ImageBody> {
  Object? _bytesSource;
  Uint8List? _bytes;

  NetSightHttpCall get call => widget.call;

  /// Image bytes of the response body, cached per body instance.
  Uint8List? _imageBytes() {
    final dynamic body = call.response?.body;
    if (!identical(body, _bytesSource)) {
      _bytesSource = body;
      _bytes = switch (body) {
        Uint8List bytes when bytes.isNotEmpty => bytes,
        List<int> list when list.isNotEmpty => Uint8List.fromList(list),
        _ => null,
      };
    }
    return _bytes;
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _imageBytes();
    Widget errorBuilder(
      BuildContext context,
      Object error,
      StackTrace? stackTrace,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.broken_image_outlined, color: NetSightAppTheme.grey),
          const SizedBox(width: 8),
          Flexible(
            child: Text(context.i18n(TranslationKey.imageLoadFailed)),
          ),
        ],
      ),
    );

    return Column(
      children: [
        if (bytes != null)
          Image.memory(bytes, fit: BoxFit.contain, errorBuilder: errorBuilder)
        else
          Image.network(
            call.uri,
            fit: BoxFit.contain,
            headers: _buildRequestHeaders(),
            errorBuilder: errorBuilder,
            loadingBuilder:
                (
                  BuildContext context,
                  Widget child,
                  ImageChunkEvent? loadingProgress,
                ) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                          : null,
                    ),
                  );
                },
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// Builds request headers to access the image.
  Map<String, String> _buildRequestHeaders() {
    final requestHeaders = <String, String>{};
    if (call.request?.headers != null) {
      requestHeaders.addAll(
        call.request!.headers.map(
          (String key, dynamic value) => MapEntry(key, value.toString()),
        ),
      );
    }
    return requestHeaders;
  }
}

/// Prompt shown instead of a very large text body until the user opts in.
class _LargeBodyPrompt extends StatelessWidget {
  const _LargeBodyPrompt({required this.length, required this.onShow});

  final int length;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SelectableText(
          '${context.i18n(TranslationKey.callResponseTooLargeToShow)}'
          '($length B)',
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onShow,
          child: Text(context.i18n(TranslationKey.callResponseBodyShow)),
        ),
        Text(context.i18n(TranslationKey.callResponseLargeBodyShowWarning)),
      ],
    );
  }
}

/// Widget which renders large body as a text, behind an opt-in prompt.
class _LargeTextBody extends StatelessWidget {
  const _LargeTextBody({
    required this.showLargeBody,
    required this.length,
    required this.onShowLargeBodyPressed,
    required this.child,
  });

  final bool showLargeBody;
  final int length;
  final void Function() onShowLargeBodyPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (showLargeBody) {
      return child;
    }
    return _LargeBodyPrompt(length: length, onShow: onShowLargeBodyPressed);
  }
}

/// Widget which renders body as a text.
class _TextBody extends StatelessWidget {
  const _TextBody({
    required this.call,
    required this.bodyText,
    required this.isFormatting,
  });

  final NetSightHttpCall call;

  /// Memoized pretty-printed body text.
  final String bodyText;
  final bool isFormatting;

  @override
  Widget build(BuildContext context) {
    final Map<String, String>? headers = call.response?.headers;
    final String? contentType = NetSightParser.getContentType(
      context: context,
      headers: headers,
    );
    final String ct = contentType?.toLowerCase() ?? '';
    final bool isJson =
        ct.contains('json') || NetSightParser.isJsonBody(call.response?.body);
    final bool isXml = ct.contains('xml');

    if (isJson && call.response?.body != null) {
      return JsonViewer(call.response?.body);
    }

    if (isXml && call.response?.body != null) {
      return XmlViewer(call.response?.body);
    }

    if (isFormatting) {
      return const CallBodyFormattingIndicator();
    }
    return SelectableText(
      bodyDisplayText(context, call.response?.body, bodyText),
    );
  }
}

/// Widget which renders body as video.
class _VideoBody extends StatelessWidget {
  const _VideoBody({required this.call});

  final NetSightHttpCall call;

  @override
  Widget build(BuildContext context) {
    final Uri? uri = Uri.tryParse(call.uri);
    return Column(
      children: [
        TextButton(
          onPressed: uri == null
              ? null
              : () async {
                  try {
                    await launchUrl(uri);
                  } catch (_) {
                    // No handler available for the URL; nothing to do.
                  }
                },
          child: Text(
            context.i18n(TranslationKey.callResponseBodyVideoWebBrowser),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Widget which renders unknown body message.
class _UnknownBody extends StatelessWidget {
  static const _contentType = "[contentType]";

  const _UnknownBody({
    required this.call,
    required this.bodyText,
    required this.showUnsupportedBody,
    required this.onShowUnsupportedBodyPressed,
  });

  final NetSightHttpCall call;
  final String bodyText;
  final bool showUnsupportedBody;
  final void Function() onShowUnsupportedBodyPressed;

  @override
  Widget build(BuildContext context) {
    final Map<String, String>? headers = call.response?.headers;
    final String contentType =
        NetSightParser.getContentType(context: context, headers: headers) ??
        context.i18n(TranslationKey.callResponseHeadersUnknown);

    if (showUnsupportedBody) {
      return SelectableText(
        bodyDisplayText(context, call.response?.body, bodyText),
      );
    } else {
      return Column(
        children: [
          SelectableText(
            context
                .i18n(TranslationKey.callResponseBodyUnknown)
                .replaceAll(_contentType, contentType),
          ),
          TextButton(
            onPressed: onShowUnsupportedBodyPressed,
            child: Text(
              context.i18n(TranslationKey.callResponseBodyUnknownShow),
            ),
          ),
        ],
      );
    }
  }
}
