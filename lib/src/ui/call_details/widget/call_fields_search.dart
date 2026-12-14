import 'package:material_ui/material_ui.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';

/// One searchable text field, such as a header name or a JSON body.
class CallSearchField {
  const CallSearchField(this.id, this.text);

  final String id;
  final String text;
}

/// Maximum number of matches that are tracked and highlighted. Searching a
/// very common character in a multi-megabyte body would otherwise create
/// hundreds of thousands of spans.
const int kMaxSearchMatches = 1000;

/// Background of the current match and of every other match. Both are opaque
/// so the dark [kSearchMatchForeground] text stays readable on dark surfaces.
const Color kSearchCurrentMatchBackground = Color(0xFFFFA801);
const Color kSearchMatchBackground = Color(0xFFFFF176);
const Color kSearchMatchForeground = Colors.black87;

class CallSearchMatch {
  const CallSearchMatch(this.fieldId, this.start, this.index);

  final String fieldId;
  final int start;

  /// Position of this match among all matches (the "current" counter).
  final int index;
}

/// Search state handed to the call details screens while rendering fields.
class CallSearchScope {
  CallSearchScope({
    required this.query,
    required List<CallSearchMatch> matches,
    required this.current,
    this.currentKey,
    this.capped = false,
  }) : _byField = _groupByField(matches),
       total = matches.length;

  final String query;
  final int current;

  /// Key attached to the current match so the screen can scroll to it.
  final GlobalKey? currentKey;

  /// True when more matches exist than [kMaxSearchMatches].
  final bool capped;

  /// Number of tracked matches.
  final int total;

  final Map<String, List<CallSearchMatch>> _byField;

  static Map<String, List<CallSearchMatch>> _groupByField(
    List<CallSearchMatch> matches,
  ) {
    final byField = <String, List<CallSearchMatch>>{};
    for (final match in matches) {
      (byField[match.fieldId] ??= <CallSearchMatch>[]).add(match);
    }
    return byField;
  }

  bool get isActive => query.isNotEmpty;

  bool hasMatch(String fieldId) => _byField.containsKey(fieldId);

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
      TextSpan(
        style: textStyle,
        children: _highlightSpans(text, fieldId, textStyle),
      ),
    );
  }

  Widget highlight(String text, {required String fieldId, TextStyle? style}) {
    final textStyle = style ?? const TextStyle();
    if (!isActive || !hasMatch(fieldId)) {
      return Text(text, style: textStyle);
    }

    // Text.rich (unlike RichText) merges the ambient DefaultTextStyle, so the
    // un-highlighted parts keep the theme's text colour.
    return Text.rich(
      TextSpan(
        style: textStyle,
        children: _highlightSpans(text, fieldId, textStyle),
      ),
    );
  }

  List<InlineSpan> _highlightSpans(
    String text,
    String fieldId,
    TextStyle baseStyle,
  ) {
    final fieldMatches = _byField[fieldId] ?? const <CallSearchMatch>[];
    const matchStyle = TextStyle(
      backgroundColor: kSearchMatchBackground,
      color: kSearchMatchForeground,
    );
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in fieldMatches) {
      final start = match.start;
      final end = start + query.length;
      if (start < cursor || end > text.length) {
        continue;
      }
      if (start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, start)));
      }
      final matchText = text.substring(start, end);
      if (match.index == current) {
        // Only the current match is a widget: it carries the key used to
        // scroll to it. Every other match is a plain coloured TextSpan.
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Container(
              key: currentKey,
              color: kSearchCurrentMatchBackground,
              child: Text(
                matchText,
                style: baseStyle.copyWith(color: kSearchMatchForeground),
              ),
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: matchText, style: matchStyle));
      }
      cursor = end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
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

  /// Test hook: number of full match recomputations across all instances.
  @visibleForTesting
  static int debugRecomputeCount = 0;

  final Key? searchKey;
  final Key? countKey;

  @override
  State<CallFieldsSearch> createState() => _CallFieldsSearchState();
}

class _CallFieldsSearchState extends State<CallFieldsSearch> {
  final TextEditingController _controller = TextEditingController();
  final GlobalKey _currentMatchKey = GlobalKey(debugLabel: 'current-match');
  List<CallSearchMatch> _matches = [];
  bool _capped = false;
  int _current = 0;
  bool _searchVisible = false;

  @override
  void didUpdateWidget(covariant CallFieldsSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Parents rebuild with fresh field lists all the time; only redo the
    // (potentially large) search when the searchable content really changed.
    if (!_sameFields(oldWidget.fields, widget.fields)) {
      _recompute(notify: false);
    }
  }

  static bool _sameFields(List<CallSearchField> a, List<CallSearchField> b) {
    if (identical(a, b)) {
      return true;
    }
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) {
        return false;
      }
      final textA = a[i].text;
      final textB = b[i].text;
      if (!identical(textA, textB) && textA != textB) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _recompute({bool notify = true}) {
    CallFieldsSearch.debugRecomputeCount++;
    final query = _controller.text.toLowerCase();
    final matches = <CallSearchMatch>[];
    var capped = false;
    if (query.isNotEmpty) {
      fields:
      for (final field in widget.fields) {
        final text = field.text.toLowerCase();
        var index = 0;
        while (true) {
          final found = text.indexOf(query, index);
          if (found == -1) {
            break;
          }
          if (matches.length >= kMaxSearchMatches) {
            capped = true;
            break fields;
          }
          matches.add(CallSearchMatch(field.id, found, matches.length));
          index = found + query.length;
        }
      }
    }

    void apply() {
      _matches = matches;
      _capped = capped;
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
        _capped = false;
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
      final context = _currentMatchKey.currentContext;
      if (mounted && context != null && context.mounted) {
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
              currentKey: _currentMatchKey,
              capped: _capped,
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
            Text(
              '$current / $total${_capped ? '+' : ''}',
              key: widget.countKey,
            ),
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
