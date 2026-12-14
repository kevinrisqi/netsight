import 'package:netsight/src/utils/conversion_utils.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';

const int _endpointMaxLines = 10;
const int _serverMaxLines = 5;

/// Widget which renders one row in calls list view. It displays general
/// information about call.
class CallListItemWidget extends StatelessWidget {
  const CallListItemWidget(this.call, this.itemClickAction, {super.key});

  final NetSightHttpCall call;
  final void Function(NetSightHttpCall) itemClickAction;

  @override
  Widget build(BuildContext context) {
    final Color requestColor = _getEndpointTextColor(context);
    final Color statusColor = _getStatusTextColor(context);
    final Brightness brightness = NetSightAppTheme.resolveBrightness(context);

    return InkWell(
      onTap: () => itemClickAction.call(call),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _EndpointAndMethod(call: call, color: requestColor),
                      const SizedBox(height: 4),
                      if (call.isReplay ||
                          call.isDuplicate ||
                          call.tag != null) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (call.isReplay)
                              Text(
                                context.i18n(TranslationKey.replay),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: NetSightAppTheme.textOn(
                                    brightness,
                                    NetSightAppTheme.orange,
                                  ),
                                ),
                              ),
                            if (call.isDuplicate)
                              Text(
                                context.i18n(TranslationKey.duplicate),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: NetSightAppTheme.textOn(
                                    brightness,
                                    NetSightAppTheme.yellow,
                                  ),
                                ),
                              ),
                            if (call.tag != null)
                              Text(
                                '${context.i18n(TranslationKey.tag)}${call.tag!}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: NetSightAppTheme.textOn(
                                    brightness,
                                    NetSightAppTheme.blue,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                      ],
                      _ServerAddress(call: call),
                      const SizedBox(height: 4),
                      _ConnectionStats(call: call),
                    ],
                  ),
                ),
                _ResponseStatus(call: call, color: statusColor),
              ],
            ),
          ),
          const Divider(height: 1, color: NetSightAppTheme.grey),
        ],
      ),
    );
  }

  /// Get response status text color based on response status.
  Color _getStatusTextColor(BuildContext context) =>
      switch (call.response?.status) {
        -1 => NetSightAppTheme.red,
        int status when status < 200 =>
          Theme.of(context).textTheme.bodyLarge?.color ?? NetSightAppTheme.grey,
        int status when status >= 200 && status < 300 => NetSightAppTheme.green,
        int status when status >= 300 && status < 400 => NetSightAppTheme.textOn(
          NetSightAppTheme.resolveBrightness(context),
          NetSightAppTheme.orange,
        ),
        int status when status >= 400 && status < 600 => NetSightAppTheme.red,
        _ => Theme.of(context).textTheme.bodyLarge!.color ?? NetSightAppTheme.grey,
      };

  /// Returns endpoint text color based on call state.
  Color _getEndpointTextColor(BuildContext context) =>
      call.loading ? NetSightAppTheme.grey : _getStatusTextColor(context);
}

/// Widget which renders server address line.
class _ServerAddress extends StatelessWidget {
  final NetSightHttpCall call;

  const _ServerAddress({required this.call});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 3),
          child: Icon(
            call.secure ? Icons.lock_outline : Icons.lock_open,
            color: call.secure ? NetSightAppTheme.green : NetSightAppTheme.red,
            size: 12,
          ),
        ),
        Expanded(
          child: Text(
            call.server,
            overflow: TextOverflow.ellipsis,
            maxLines: _serverMaxLines,
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ],
    );
  }
}

/// Widget which renders endpoint and the HTTP method line.
class _EndpointAndMethod extends StatelessWidget {
  final NetSightHttpCall call;
  final Color color;

  const _EndpointAndMethod({required this.call, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(call.method, style: TextStyle(fontSize: 16, color: color)),
        const Padding(padding: EdgeInsets.only(left: 10)),
        Flexible(
          // ignore: avoid_unnecessary_containers
          child: Container(
            child: Text(
              call.endpoint,
              maxLines: _endpointMaxLines,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, color: color),
            ),
          ),
        ),
      ],
    );
  }
}

/// Widget which renders response status line.
class _ResponseStatus extends StatelessWidget {
  final NetSightHttpCall call;
  final Color color;

  const _ResponseStatus({required this.call, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 50,
      child: Column(
        children: [
          if (call.loading) ...[
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  NetSightAppTheme.lightRed,
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (call.response != null)
            Text(
              _getStatus(context, call.response!),
              style: TextStyle(fontSize: 16, color: color),
            ),
        ],
      ),
    );
  }

  /// Get status based on [response].
  String _getStatus(BuildContext context, NetSightHttpResponse response) =>
      switch (response.status) {
        -1 => context.i18n(TranslationKey.callStatusError),
        0 => '???',
        _ => '${response.status}',
      };
}

/// Widget which renders connection stats based on [call].
class _ConnectionStats extends StatelessWidget {
  final NetSightHttpCall call;

  const _ConnectionStats({required this.call});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            call.request?.time != null
                ? _formatTime(call.request!.time)
                : context.i18n(TranslationKey.notAvailable),
            style: const TextStyle(fontSize: 12),
          ),
        ),
        Flexible(
          child: Text(
            ConversionUtils.formatTime(call.duration),
            style: const TextStyle(fontSize: 12),
          ),
        ),
        Flexible(
          child: Text(
            '${ConversionUtils.formatBytes(call.request?.size ?? 0)} / '
            '${ConversionUtils.formatBytes(call.response?.size ?? 0)}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }

  /// Formats call time.
  String _formatTime(DateTime time) =>
      '${formatTimeUnit(time.hour)}:'
      '${formatTimeUnit(time.minute)}:'
      '${formatTimeUnit(time.second)}:'
      '${formatTimeUnit(time.millisecond)}';

  /// Format one of time units.
  String formatTimeUnit(int timeUnit) => timeUnit.toString().padLeft(2, '0');
}
