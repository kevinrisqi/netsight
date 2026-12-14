import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/call_details/widget/call_fields_search.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_json_highlight.dart';
import 'package:material_ui/material_ui.dart';

/// Number of lines rendered inside one [SelectableText] chunk.
const int kSimpleBodyChunkLines = 200;

/// Renders final (already pretty-printed) Simple body text as monospace,
/// selectable text.
///
/// The text is split into chunks of [kSimpleBodyChunkLines] lines and each
/// chunk is rendered as a single [SelectableText] inside a lazily built
/// [SliverList], so only chunks near the viewport are built. This widget
/// never formats text itself — formatting (including the off-thread path
/// for large bodies) is the caller's responsibility, memoized in the screen
/// State.
///
/// When [isFormatting] is true a parsing indicator is shown instead. When a
/// [CallSearchScope] is active, matches from the shared highlight logic are
/// applied to the whole text.
class CallSimpleBody extends StatelessWidget {
  const CallSimpleBody({
    required this.text,
    required this.fieldId,
    this.scope,
    this.isFormatting = false,
    this.isJson = false,
    super.key,
  });

  /// Final text to display.
  final String text;

  /// Id used to look up search matches in [scope].
  final String fieldId;

  /// Active search scope, if any.
  final CallSearchScope? scope;

  /// True while a large body is being formatted off the UI thread.
  final bool isFormatting;

  /// True when [text] is JSON and should be syntax-highlighted.
  final bool isJson;

  @override
  Widget build(BuildContext context) {
    if (isFormatting) {
      return SliverToBoxAdapter(
        child: Padding(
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
        ),
      );
    }

    final textStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurface,
    );

    final activeScope = scope;
    if (activeScope != null && activeScope.isActive) {
      // Reuse the shared highlight logic from CallFieldsSearch. The whole
      // text is rendered at once here: matches need global offsets, and
      // search is an explicit user action (not the resting state).
      return SliverToBoxAdapter(
        child: Opacity(
          opacity: activeScope.hasMatch(fieldId) ? 1.0 : 0.35,
          child: activeScope.highlight(
            text,
            fieldId: fieldId,
            style: textStyle,
          ),
        ),
      );
    }

    final chunks = _chunkText(text, kSimpleBodyChunkLines);
    return SliverList.builder(
      itemCount: chunks.length,
      itemBuilder: (context, index) {
        final chunk = chunks[index];
        if (isJson) {
          return NetSightJsonHighlight(text: chunk, style: textStyle);
        }
        return SelectableText(chunk, style: textStyle);
      },
    );
  }

  static List<String> _chunkText(String text, int linesPerChunk) {
    if (text.isEmpty) {
      return const [''];
    }
    final lines = text.split('\n');
    final chunks = <String>[];
    for (var start = 0; start < lines.length; start += linesPerChunk) {
      final end = start + linesPerChunk > lines.length
          ? lines.length
          : start + linesPerChunk;
      chunks.add(lines.sublist(start, end).join('\n'));
    }
    return chunks;
  }
}
