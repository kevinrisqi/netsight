import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Section label with optional copy and search actions.
class CallSectionHeader extends StatelessWidget {
  const CallSectionHeader({
    required this.label,
    super.key,
    this.onCopy,
    this.onSearch,
    this.searchActive = false,
    this.copyKey,
    this.searchKey,
  });

  final String label;
  final VoidCallback? onCopy;
  final VoidCallback? onSearch;
  final bool searchActive;
  final Key? copyKey;
  final Key? searchKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ),
        if (onSearch != null)
          IconButton(
            key: searchKey,
            icon: Icon(searchActive ? Icons.close : Icons.search, size: 18),
            tooltip: context.i18n(TranslationKey.searchBody),
            onPressed: onSearch,
          ),
        if (onCopy != null)
          IconButton(
            key: copyKey,
            icon: const Icon(Icons.copy, size: 18),
            tooltip: context.i18n(TranslationKey.copySection),
            onPressed: onCopy,
          ),
      ],
    );
  }
}
