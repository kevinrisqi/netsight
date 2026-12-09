import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/utils/conversion_utils.dart';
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
import 'package:netsight/src/utils/num_comparison.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Screen which displays information about HTTP call response.
class CallResponseScreen extends StatelessWidget {
  const CallResponseScreen({super.key, required this.call, this.visibility});

  final NetSightHttpCall call;
  final NetSightVisibilityController? visibility;

  bool _hidden(NetSightVisibilitySection section) =>
      visibility?.isHidden(section) ?? false;

  @override
  Widget build(BuildContext context) {
    if (call.loading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [CircularProgressIndicator(), Text('Awaiting response...')],
        ),
      );
    }

    final effective = visibility?.effective ?? const NetSightVisibilityConfig();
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
    final bodyText = hideBody
        ? ''
        : NetSightCopyUtils.responseBody(call, visibility: effective);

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
                  ),
                const SizedBox(height: 64),
              ],
            ),
          ),
        ),
      ),
    );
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
  });

  final NetSightHttpCall call;
  final NetSightVisibilityController? visibility;
  final CallSearchScope scope;
  final String bodyText;

  @override
  State<_BodyDataColumn> createState() => _BodyDataColumnState();
}

class _BodyDataColumnState extends State<_BodyDataColumn> {
  static const String _imageContentType = 'image';
  static const String _videoContentType = 'video';
  static const String _jsonContentType = 'json';
  static const String _xmlContentType = 'xml';
  static const String _textContentType = 'text';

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
        child: widget.scope.highlight(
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
      if (_isLargeResponseBody()) {
        return _LargeTextBody(
          showLargeBody: _showLargeBody,
          call: call,
          onShowLargeBodyPressed: onShowLargeBodyPressed,
        );
      } else {
        return _TextBody(call: call);
      }
    } else {
      return _UnknownBody(
        call: call,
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

  /// Checks whether content type of response is text.
  bool _isTextResponse() {
    final responseContentTypeLowerCase = _getContentTypeOfResponse()!
        .toLowerCase();

    return responseContentTypeLowerCase.contains(_jsonContentType) ||
        responseContentTypeLowerCase.contains(_xmlContentType) ||
        responseContentTypeLowerCase.contains(_textContentType);
  }

  /// Parses headers and returns content type of response. It may return null.
  String? _getContentTypeOfResponse() {
    return NetSightParser.getContentType(
      context: context,
      headers: call.response?.headers,
    );
  }

  /// Checks whether response body is large (more than [_largeOutputSize].
  bool _isLargeResponseBody() {
    if (_getContentTypeOfResponse()?.toLowerCase().contains('json') ?? false) {
      return false; // JsonViewer handles large payloads efficiently
    }

    final dynamic body = call.response?.body;
    if (body is String) {
      return body.length > _largeOutputSize;
    }
    if (body is List || body is Map) {
      return false; // Lists/Maps are usually JSON, but if not, avoid expensive .toString()
    }

    return body?.toString().length.gt(_largeOutputSize) ?? false;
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
class _ImageBody extends StatelessWidget {
  const _ImageBody({required this.call});

  final NetSightHttpCall call;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Image.network(
          call.uri,
          fit: BoxFit.fill,
          headers: _buildRequestHeaders(),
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

/// Widget which renders large body as a text.
class _LargeTextBody extends StatelessWidget {
  const _LargeTextBody({
    required this.showLargeBody,
    required this.call,
    required this.onShowLargeBodyPressed,
  });

  final bool showLargeBody;
  final NetSightHttpCall call;
  final void Function() onShowLargeBodyPressed;

  @override
  Widget build(BuildContext context) {
    if (showLargeBody) {
      return _TextBody(call: call);
    } else {
      return Column(
        children: [
          SelectableText(
            '${context.i18n(TranslationKey.callResponseTooLargeToShow)}'
            '(${call.response?.body.toString().length ?? 0} B)',
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onShowLargeBodyPressed,
            child: Text(context.i18n(TranslationKey.callResponseBodyShow)),
          ),
          Text(context.i18n(TranslationKey.callResponseLargeBodyShowWarning)),
        ],
      );
    }
  }
}

/// Widget which renders body as a text.
class _TextBody extends StatelessWidget {
  const _TextBody({required this.call});

  final NetSightHttpCall call;

  @override
  Widget build(BuildContext context) {
    final Map<String, String>? headers = call.response?.headers;
    final String? contentType = NetSightParser.getContentType(
      context: context,
      headers: headers,
    );
    final String ct = contentType?.toLowerCase() ?? '';
    final bool isJson = ct.contains('json');
    final bool isXml = ct.contains('xml');

    if (isJson && call.response?.body != null) {
      return JsonViewer(call.response?.body);
    }

    if (isXml && call.response?.body != null) {
      return XmlViewer(call.response?.body);
    }

    final String bodyContent = NetSightParser.formatBody(
      context: context,
      body: call.response?.body,
      contentType: NetSightParser.getContentType(
        context: context,
        headers: headers,
      ),
    );
    return SelectableText(bodyContent);
  }
}

/// Widget which renders body as video.
class _VideoBody extends StatelessWidget {
  const _VideoBody({required this.call});

  final NetSightHttpCall call;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextButton(
          child: Text(
            context.i18n(TranslationKey.callResponseBodyVideoWebBrowser),
          ),
          onPressed: () async {
            await launchUrl(Uri.parse(call.uri));
          },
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
    required this.showUnsupportedBody,
    required this.onShowUnsupportedBodyPressed,
  });

  final NetSightHttpCall call;
  final bool showUnsupportedBody;
  final void Function() onShowUnsupportedBodyPressed;

  @override
  Widget build(BuildContext context) {
    final Map<String, String>? headers = call.response?.headers;
    final String contentType =
        NetSightParser.getContentType(context: context, headers: headers) ??
        context.i18n(TranslationKey.callResponseHeadersUnknown);

    if (showUnsupportedBody) {
      final bodyContent = NetSightParser.formatBody(
        context: context,
        body: call.response?.body,
        contentType: NetSightParser.getContentType(
          context: context,
          headers: headers,
        ),
      );
      return SelectableText(bodyContent);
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
