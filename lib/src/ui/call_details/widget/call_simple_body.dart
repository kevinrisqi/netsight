import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/call_details/widget/call_fields_search.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_json_highlight.dart';
import 'package:material_ui/material_ui.dart';

/// Number of lines rendered inside one [SelectableText] chunk.
const int kSimpleBodyChunkLines = 200;

/// Maximum characters in one rendered piece of a single unbroken line, and
/// the soft character budget of a multi-line chunk. Line-based chunking
/// alone does not help a multi-megabyte single-line body.
const int kSimpleBodyChunkChars = 10000;

/// Splits [text] into chunks of at most [linesPerChunk] lines and roughly
/// [maxChars] characters. Lines longer than [maxChars] are cut into
/// [maxChars]-sized pieces, each in its own chunk (so no newline is inserted
/// into the visible text beyond the piece boundary).
List<String> chunkSimpleBodyText(
  String text, {
  int linesPerChunk = kSimpleBodyChunkLines,
  int maxChars = kSimpleBodyChunkChars,
}) {
  if (text.isEmpty) {
    return const [''];
  }
  final chunks = <String>[];
  final buffer = <String>[];
  var bufferChars = 0;

  void flush() {
    if (buffer.isNotEmpty) {
      chunks.add(buffer.join('\n'));
      buffer.clear();
      bufferChars = 0;
    }
  }

  for (final line in text.split('\n')) {
    if (line.length > maxChars) {
      flush();
      for (var start = 0; start < line.length; start += maxChars) {
        final end = start + maxChars > line.length ? line.length : start + maxChars;
        chunks.add(line.substring(start, end));
      }
      continue;
    }
    if (buffer.isNotEmpty && bufferChars + line.length > maxChars * 5) {
      flush();
    }
    buffer.add(line);
    bufferChars += line.length;
    if (buffer.length >= linesPerChunk) {
      flush();
    }
  }
  flush();
  return chunks;
}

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
class CallSimpleBody extends StatefulWidget {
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
  State<CallSimpleBody> createState() => _CallSimpleBodyState();
}

class _CallSimpleBodyState extends State<CallSimpleBody> {
  String? _chunkedText;
  List<String> _chunks = const [];

  /// Chunks of [text], recomputed only when the text changes.
  List<String> _chunksFor(String text) {
    if (!identical(text, _chunkedText) && text != _chunkedText) {
      _chunkedText = text;
      _chunks = chunkSimpleBodyText(text);
    }
    return _chunks;
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final fieldId = widget.fieldId;
    final scope = widget.scope;
    final isFormatting = widget.isFormatting;
    final isJson = widget.isJson;
    if (isFormatting) {
      return const SliverToBoxAdapter(child: CallBodyFormattingIndicator());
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

    final chunks = _chunksFor(text);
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
}

/// "Parsing JSON..." row shown while a large body is formatted off-thread.
class CallBodyFormattingIndicator extends StatelessWidget {
  const CallBodyFormattingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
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
}
