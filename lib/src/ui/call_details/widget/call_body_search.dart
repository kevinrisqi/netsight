import 'package:material_ui/material_ui.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/call_details/widget/call_section_header.dart';
import 'package:netsight/src/ui/common/context_ext.dart';

/// Body section with a toggleable search field and highlighted matches.
class CallBodySearch extends StatefulWidget {
  const CallBodySearch({
    required this.label,
    required this.text,
    required this.onCopy,
    required this.child,
    super.key,
    this.enableSearch = true,
    this.copyKey,
    this.searchKey,
    this.countKey,
  });

  final String label;
  final String text;
  final VoidCallback onCopy;
  final Widget child;
  final bool enableSearch;
  final Key? copyKey;
  final Key? searchKey;
  final Key? countKey;

  @override
  State<CallBodySearch> createState() => _CallBodySearchState();
}

class _CallBodySearchState extends State<CallBodySearch> {
  static const Color _matchColor = Color(0x80fff176);
  static const Color _currentMatchColor = Color(0x80ffa801);

  final TextEditingController _controller = TextEditingController();
  final List<GlobalKey> _matchKeys = [];
  bool _searchVisible = false;
  List<int> _starts = [];
  int _current = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_updateMatches);
  }

  @override
  void dispose() {
    _controller.removeListener(_updateMatches);
    _controller.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searchVisible = !_searchVisible;
      if (!_searchVisible) {
        _controller.clear();
        _starts = [];
        _current = 0;
      }
    });
  }

  void _updateMatches() {
    final query = _controller.text.toLowerCase();
    final text = widget.text.toLowerCase();
    final starts = <int>[];
    if (query.isNotEmpty) {
      var index = 0;
      while (true) {
        final found = text.indexOf(query, index);
        if (found == -1) {
          break;
        }
        starts.add(found);
        index = found + query.length;
      }
    }
    setState(() {
      _starts = starts;
      if (_current >= starts.length) {
        _current = 0;
      }
    });
  }

  void _move(int offset) {
    if (_starts.isEmpty) {
      return;
    }
    final next = (_current + offset) % _starts.length;
    setState(() => _current = next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _matchKeys[next].currentContext;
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CallSectionHeader(
          label: widget.label,
          onCopy: widget.onCopy,
          onSearch: widget.enableSearch ? _toggleSearch : null,
          searchActive: _searchVisible,
          copyKey: widget.copyKey,
          searchKey: widget.searchKey,
        ),
        if (_searchVisible) _buildSearchControls(context),
        const SizedBox(height: 4),
        if (_searchVisible && _controller.text.isNotEmpty)
          _buildHighlightedText(context)
        else
          widget.child,
      ],
    );
  }

  Widget _buildSearchControls(BuildContext context) {
    final total = _starts.length;
    final current = total == 0 ? 0 : _current + 1;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          TextField(
            controller: _controller,
            decoration: InputDecoration(
              hintText: context.i18n(TranslationKey.searchBodyHint),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _move(1),
          ),
          Row(
            children: [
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
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightedText(BuildContext context) {
    final query = _controller.text;
    if (_matchKeys.length != _starts.length) {
      _matchKeys
        ..clear()
        ..addAll(List.generate(_starts.length, (_) => GlobalKey()));
    }

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (var i = 0; i < _starts.length; i++) {
      final start = _starts[i];
      final end = start + query.length;
      if (start > cursor) {
        spans.add(TextSpan(text: widget.text.substring(cursor, start)));
      }
      spans.add(
        WidgetSpan(
          child: Container(
            key: _matchKeys[i],
            color: i == _current ? _currentMatchColor : _matchColor,
            child: Text(widget.text.substring(start, end)),
          ),
        ),
      );
      cursor = end;
    }
    if (cursor < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(cursor)));
    }

    return RichText(
      text: TextSpan(
        style: DefaultTextStyle.of(context).style,
        children: spans,
      ),
    );
  }
}
