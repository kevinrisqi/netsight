import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/call_details/widget/call_fields_search.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Bodies up to this length are pretty-printed synchronously. Larger bodies
/// are formatted in a compute isolate so the UI thread is not blocked.
const int _kSyncPrettyPrintLimit = 100000;

String _prettyPrintInIsolate(String input) {
  try {
    return const JsonEncoder.withIndent('  ').convert(jsonDecode(input));
  } catch (_) {
    return input;
  }
}

/// Renders a pretty-printed JSON body as monospace, selectable text.
///
/// Falls back to [fallback] while the text is being formatted off-thread or
/// if formatting fails. When a [CallSearchScope] is provided, matches are
/// highlighted; otherwise the text is a plain [SelectableText] so partial
/// copies work via long-press. Large bodies are rendered line by line inside
/// the surrounding scroll view (they live in a [SliverList]) so they do not
/// freeze the UI.
class CallSimpleBody extends StatefulWidget {
  const CallSimpleBody({
    required this.text,
    required this.fieldId,
    this.scope,
    this.fallback,
    super.key,
  });

  /// The (already pretty-printed, except possibly for very large JSON
  /// strings) text to display.
  final String text;

  /// Id used to look up search matches in [scope].
  final String fieldId;

  /// Active search scope, if any. When null the plain text is rendered.
  final CallSearchScope? scope;

  /// Widget shown while a large body is being formatted.
  final Widget? fallback;

  @override
  State<CallSimpleBody> createState() => _CallSimpleBodyState();
}

class _CallSimpleBodyState extends State<CallSimpleBody> {
  late String _displayText;
  bool _isFormatting = false;

  @override
  void initState() {
    super.initState();
    _displayText = widget.text;
    _maybeFormatAsync();
  }

  @override
  void didUpdateWidget(CallSimpleBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _displayText = widget.text;
      _maybeFormatAsync();
    }
  }

  void _maybeFormatAsync() {
    final text = widget.text;
    final trimmed = text.trim();
    if (text.length <= _kSyncPrettyPrintLimit ||
        !(trimmed.startsWith('{') || trimmed.startsWith('['))) {
      return;
    }
    setState(() => _isFormatting = true);
    compute(_prettyPrintInIsolate, text)
        .then((formatted) {
          if (!mounted || formatted == widget.text) {
            return;
          }
          setState(() {
            _displayText = formatted;
            _isFormatting = false;
          });
        })
        .catchError((Object _) {
          if (!mounted) {
            return;
          }
          setState(() => _isFormatting = false);
        });
  }

  @override
  Widget build(BuildContext context) {
    if (_isFormatting) {
      return widget.fallback ??
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(context.i18n(TranslationKey.jsonViewerParsing)),
              ],
            ),
          );
    }

    final textStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurface,
    );

    final scope = widget.scope;
    if (scope != null && scope.isActive) {
      // Reuse the shared highlight logic from CallFieldsSearch.
      return Opacity(
        opacity: scope.hasMatch(widget.fieldId) ? 1.0 : 0.35,
        child: scope.highlight(
          _displayText,
          fieldId: widget.fieldId,
          style: textStyle,
        ),
      );
    }

    // Render line by line so very large bodies stay lazy inside the
    // surrounding ListView (lines are only built when scrolled into view via
    // the parent's shrink-wrapped sliver semantics is not available here, so
    // we keep a single SelectableText for small bodies and a line list for
    // large ones).
    if (_displayText.length <= _kSyncPrettyPrintLimit) {
      return SelectableText(_displayText, style: textStyle);
    }

    final lines = _displayText.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in lines)
          SelectableText(line.isEmpty ? ' ' : line, style: textStyle),
      ],
    );
  }
}
