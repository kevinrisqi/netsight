import 'package:material_ui/material_ui.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';

/// One searchable text field, such as a header name or a JSON body.
class CallSearchField {
  const CallSearchField(this.id, this.text);

  final String id;
  final String text;
}

class CallSearchMatch {
  const CallSearchMatch(this.fieldId, this.start, this.key);

  final String fieldId;
  final int start;
  final GlobalKey key;
}

/// Search state handed to the call details screens while rendering fields.
class CallSearchScope {
  CallSearchScope({
    required this.query,
    required this._matches,
    required this.current,
  });

  final String query;
  final List<CallSearchMatch> _matches;
  final int current;

  bool get isActive => query.isNotEmpty;

  bool hasMatch(String fieldId) =>
      _matches.any((match) => match.fieldId == fieldId);

  /// Displays [text] with match highlighting, staying text-selectable so
  /// pretty-printed bodies can still be copied by selection.
  Widget highlightSelectable(
    String text, {
    required String fieldId,
    TextStyle? style,
  }) {
    final textStyle = style ?? const TextStyle();
    if (!isActive || !hasMatch(fieldId)) {
      return SelectableText(text, style: textStyle);
    }
    return SelectableText.rich(
      TextSpan(style: textStyle, children: _highlightSpans(text, fieldId)),
    );
  }

  Widget highlight(String text, {required String fieldId, TextStyle? style}) {
    final textStyle = style ?? const TextStyle();
    final fieldMatches = _matches
        .where((match) => match.fieldId == fieldId)
        .toList();
    if (!isActive || fieldMatches.isEmpty) {
      return Text(text, style: textStyle);
    }

    return RichText(
      text: TextSpan(
        style: textStyle,
        children: _highlightSpans(text, fieldId),
      ),
    );
  }

  List<InlineSpan> _highlightSpans(String text, String fieldId) {
    final textStyle = const TextStyle();
    final fieldMatches = _matches
        .where((match) => match.fieldId == fieldId)
        .toList();
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in fieldMatches) {
      final start = match.start;
      final end = start + query.length;
      if (start < cursor || end > text.length) {
        continue;
      }
      if (start > cursor) {
        spans.add(
          TextSpan(text: text.substring(cursor, start), style: textStyle),
        );
      }
      spans.add(
        WidgetSpan(
          child: Container(
            key: match.key,
            color: _matches.indexOf(match) == current
                ? const Color(0x80ffa801)
                : const Color(0x80fff176),
            child: Text(text.substring(start, end), style: textStyle),
          ),
        ),
      );
      cursor = end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: textStyle));
    }
    return spans;
  }
}

/// Key/value row that dims itself when none of its fields match the query.
class CallSearchRow extends StatelessWidget {
  const CallSearchRow({
    required this.scope,
    required this.label,
    required this.labelId,
    super.key,
    this.value,
    this.valueId,
  });

  final CallSearchScope scope;
  final String label;
  final String labelId;
  final String? value;
  final String? valueId;

  @override
  Widget build(BuildContext context) {
    final matched =
        scope.hasMatch(labelId) ||
        (valueId != null && scope.hasMatch(valueId!));
    final opacity = scope.isActive && !matched ? 0.35 : 1.0;

    return Opacity(
      opacity: opacity,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: scope.highlight(
              label,
              fieldId: labelId,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const Padding(padding: EdgeInsets.only(left: 5)),
          Flexible(
            child: value != null
                ? scope.highlight(value!, fieldId: valueId!)
                : const SizedBox(),
          ),
          const Padding(padding: EdgeInsets.only(bottom: 18)),
        ],
      ),
    );
  }
}

/// Tab-level search bar plus the searchable content builder.
class CallFieldsSearch extends StatefulWidget {
  const CallFieldsSearch({
    required this.fields,
    required this.builder,
    super.key,
    this.searchKey,
    this.countKey,
  });

  final List<CallSearchField> fields;
  final Widget Function(BuildContext context, CallSearchScope scope) builder;
  final Key? searchKey;
  final Key? countKey;

  @override
  State<CallFieldsSearch> createState() => _CallFieldsSearchState();
}

class _CallFieldsSearchState extends State<CallFieldsSearch> {
  final TextEditingController _controller = TextEditingController();
  List<CallSearchMatch> _matches = [];
  int _current = 0;
  bool _searchVisible = false;

  @override
  void didUpdateWidget(covariant CallFieldsSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fields != widget.fields) {
      _recompute(notify: false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _recompute({bool notify = true}) {
    final query = _controller.text.toLowerCase();
    final matches = <CallSearchMatch>[];
    if (query.isNotEmpty) {
      for (final field in widget.fields) {
        final text = field.text.toLowerCase();
        var index = 0;
        while (true) {
          final found = text.indexOf(query, index);
          if (found == -1) {
            break;
          }
          matches.add(
            CallSearchMatch(field.id, found, GlobalKey(debugLabel: field.id)),
          );
          index = found + query.length;
        }
      }
    }

    void apply() {
      _matches = matches;
      if (_current >= _matches.length) {
        _current = 0;
      }
    }

    if (notify) {
      setState(apply);
    } else {
      apply();
    }
  }

  void _toggle() {
    setState(() {
      _searchVisible = !_searchVisible;
      if (!_searchVisible) {
        _controller.clear();
        _matches = [];
        _current = 0;
      }
    });
  }

  void _move(int offset) {
    if (_matches.isEmpty) {
      return;
    }
    final next = (_current + offset) % _matches.length;
    setState(() => _current = next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _matches[next].key.currentContext;
      if (context != null) {
        Scrollable.ensureVisible(
          context,
          alignment: 0.4,
          duration: const Duration(milliseconds: 200),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildSearchBar(context),
        Expanded(
          child: widget.builder(
            context,
            CallSearchScope(
              query: _controller.text,
              matches: _matches,
              current: _current,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final total = _matches.length;
    final current = total == 0 ? 0 : _current + 1;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          IconButton(
            key: widget.searchKey,
            icon: Icon(_searchVisible ? Icons.close : Icons.search, size: 20),
            tooltip: context.i18n(TranslationKey.searchFields),
            onPressed: _toggle,
          ),
          if (_searchVisible) ...[
            Expanded(
              child: TextField(
                controller: _controller,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: context.i18n(TranslationKey.searchFieldsHint),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.search,
                onChanged: (_) => _recompute(),
                onSubmitted: (_) => _move(1),
              ),
            ),
            Text('$current / $total', key: widget.countKey),
            IconButton(
              icon: const Icon(Icons.keyboard_arrow_up, size: 18),
              tooltip: context.i18n(TranslationKey.previousMatch),
              onPressed: () => _move(-1),
            ),
            IconButton(
              icon: const Icon(Icons.keyboard_arrow_down, size: 18),
              tooltip: context.i18n(TranslationKey.nextMatch),
              onPressed: () => _move(1),
            ),
          ] else
            Expanded(child: Text(context.i18n(TranslationKey.searchFields))),
        ],
      ),
    );
  }
}
