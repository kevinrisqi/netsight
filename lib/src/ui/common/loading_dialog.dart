import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/netsight_general_dialog.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';

class LoadingDialog extends StatelessWidget {
  const LoadingDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: NetSightAppTheme.getTheme(
        NetSightAppTheme.resolveBrightness(context),
      ),
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(color: NetSightAppTheme.lightRed),
            const SizedBox(width: 16),
            Expanded(child: Text(context.i18n(TranslationKey.saveLoading))),
          ],
        ),
      ),
    );
  }

  static void show(BuildContext context) {
    final navigator = Navigator.maybeOf(context);
    if (navigator == null) {
      return;
    }
    NetSightGeneralDialog.showNetSightDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const LoadingDialog(),
    );
  }

  static void hide(BuildContext context) {
    final navigator = Navigator.maybeOf(context);
    if (navigator == null) {
      return;
    }
    navigator.pop();
  }
}
