import 'package:netsight/src/model/netsight_details_view.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Segmented toggle switching between the Simple and Detail presentations
/// of the Request and Response tabs.
class CallDetailsViewToggle extends StatelessWidget {
  const CallDetailsViewToggle({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final NetSightDetailsView value;
  final ValueChanged<NetSightDetailsView> onChanged;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SegmentedButton<NetSightDetailsView>(
        key: const ValueKey('call-details-view-toggle'),
        segments: [
          ButtonSegment<NetSightDetailsView>(
            value: NetSightDetailsView.simple,
            label: Text(context.i18n(TranslationKey.detailsSimple)),
            icon: const Icon(Icons.article_outlined, size: 18),
          ),
          ButtonSegment<NetSightDetailsView>(
            value: NetSightDetailsView.detail,
            label: Text(context.i18n(TranslationKey.detailsDetail)),
            icon: const Icon(Icons.list_alt, size: 18),
          ),
        ],
        selected: {value},
        onSelectionChanged: (selection) => onChanged(selection.first),
        showSelectedIcon: false,
        style: const ButtonStyle(
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}
