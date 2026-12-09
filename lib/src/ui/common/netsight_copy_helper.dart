import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';

/// Copies text to the clipboard and reports the result with a SnackBar.
class NetSightCopyHelper {
  static const String _whatPlaceholder = '[what]';

  static void copy(BuildContext context, String text, String what) {
    if (text.isEmpty) {
      _showSnackBar(context, context.i18n(TranslationKey.copyNothing));
      return;
    }

    Clipboard.setData(ClipboardData(text: text));
    _showSnackBar(
      context,
      context
          .i18n(TranslationKey.copiedWhat)
          .replaceAll(_whatPlaceholder, what),
    );
  }

  static void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
