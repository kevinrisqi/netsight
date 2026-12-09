import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Muted placeholder displayed for a section hidden in the inspector.
class CallHiddenRow extends StatelessWidget {
  const CallHiddenRow({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: NetSightAppTheme.grey,
      fontStyle: FontStyle.italic,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Flexible(
            child: SelectableText(
              name,
              style: style.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 6),
          SelectableText(context.i18n(TranslationKey.hidden), style: style),
        ],
      ),
    );
  }
}
