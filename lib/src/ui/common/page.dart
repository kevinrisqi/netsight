import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Common page widget which is used across NetSight pages.
class BasePage extends StatelessWidget {
  const BasePage({super.key, this.core, required this.child});

  final NetSightCore? core;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    Widget content = Theme(
      data: NetSightAppTheme.getTheme(
        NetSightAppTheme.resolveBrightness(context),
      ),
      child: child,
    );

    if (Localizations.of<MaterialLocalizations>(
          context,
          MaterialLocalizations,
        ) ==
        null) {
      content = Localizations(
        locale: const Locale('en', 'US'),
        delegates: const [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        child: content,
      );
    }

    return Directionality(
      textDirection:
          core?.configuration.directionality ??
          Directionality.maybeOf(context) ??
          TextDirection.ltr,
      child: content,
    );
  }
}
