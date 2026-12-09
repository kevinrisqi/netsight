import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/core/netsight_visibility_controller.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/page.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Page with runtime switches for hiding sections of call details.
class SettingsPage extends StatelessWidget {
  const SettingsPage({required this.core, super.key});

  final NetSightCore core;

  @override
  Widget build(BuildContext context) {
    return BasePage(
      core: core,
      child: Scaffold(
        appBar: AppBar(title: Text(context.i18n(TranslationKey.settingsTitle))),
        body: ValueListenableBuilder(
          valueListenable: core.visibility,
          builder: (context, _, _) => ListView(
            children: [
              _SectionHeader(
                title: context.i18n(TranslationKey.settingsVisibility),
              ),
              _Section(
                title: context.i18n(TranslationKey.settingsRequestSection),
                sections: const [
                  NetSightVisibilitySection.hideRequestHeaders,
                  NetSightVisibilitySection.hideRequestQueryParameters,
                  NetSightVisibilitySection.hideRequestCookies,
                  NetSightVisibilitySection.hideRequestFormData,
                  NetSightVisibilitySection.hideRequestBody,
                ],
                core: core,
              ),
              _Section(
                title: context.i18n(TranslationKey.settingsResponseSection),
                sections: const [
                  NetSightVisibilitySection.hideResponseHeaders,
                  NetSightVisibilitySection.hideResponseBody,
                  NetSightVisibilitySection.hideResponseStatus,
                  NetSightVisibilitySection.hideResponseSize,
                ],
                core: core,
              ),
              _Section(
                title: context.i18n(TranslationKey.settingsOverviewSection),
                sections: const [
                  NetSightVisibilitySection.hideServer,
                  NetSightVisibilitySection.hideClient,
                  NetSightVisibilitySection.hideTag,
                ],
                core: core,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: NetSightAppTheme.lightRed,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.sections,
    required this.core,
  });

  final String title;
  final List<NetSightVisibilitySection> sections;
  final NetSightCore core;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: title),
        for (final section in sections)
          _VisibilitySwitch(section: section, core: core),
        const Divider(),
      ],
    );
  }
}

class _VisibilitySwitch extends StatelessWidget {
  const _VisibilitySwitch({required this.section, required this.core});

  final NetSightVisibilitySection section;
  final NetSightCore core;

  @override
  Widget build(BuildContext context) {
    final controller = core.visibility;
    final locked = controller.isLocked(section);

    return SwitchListTile(
      key: ValueKey<NetSightVisibilitySection>(section),
      title: Text(context.i18n(_label(section))),
      subtitle: locked
          ? Text(context.i18n(TranslationKey.settingsLockedHint))
          : null,
      value: controller.isHidden(section),
      onChanged: locked
          ? null
          : (hidden) => controller.setHidden(section, hidden),
    );
  }

  TranslationKey _label(NetSightVisibilitySection section) {
    return switch (section) {
      NetSightVisibilitySection.hideRequestHeaders =>
        TranslationKey.settingsHideRequestHeaders,
      NetSightVisibilitySection.hideRequestQueryParameters =>
        TranslationKey.settingsHideRequestQueryParameters,
      NetSightVisibilitySection.hideRequestCookies =>
        TranslationKey.settingsHideRequestCookies,
      NetSightVisibilitySection.hideRequestFormData =>
        TranslationKey.settingsHideRequestFormData,
      NetSightVisibilitySection.hideRequestBody =>
        TranslationKey.settingsHideRequestBody,
      NetSightVisibilitySection.hideResponseHeaders =>
        TranslationKey.settingsHideResponseHeaders,
      NetSightVisibilitySection.hideResponseBody =>
        TranslationKey.settingsHideResponseBody,
      NetSightVisibilitySection.hideResponseStatus =>
        TranslationKey.settingsHideResponseStatus,
      NetSightVisibilitySection.hideResponseSize =>
        TranslationKey.settingsHideResponseSize,
      NetSightVisibilitySection.hideServer => TranslationKey.settingsHideServer,
      NetSightVisibilitySection.hideClient => TranslationKey.settingsHideClient,
      NetSightVisibilitySection.hideTag => TranslationKey.settingsHideTag,
    };
  }
}
