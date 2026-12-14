import 'dart:async';
import 'dart:math' as math;

import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/utils/conversion_utils.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:material_ui/material_ui.dart';

class TimelineScreen extends StatefulWidget {
  final NetSightCore netsightCore;
  final void Function(NetSightHttpCall) onListItemPressed;

  /// Whether the timeline is the tab currently shown. While false the live
  /// refresh of pending calls is paused (the screen stays alive inside the
  /// tab view, so it would otherwise keep rebuilding while hidden).
  final bool isActive;

  const TimelineScreen({
    super.key,
    required this.netsightCore,
    required this.onListItemPressed,
    this.isActive = true,
  });

  /// Test hook: number of live-refresh ticks fired by all timelines.
  @visibleForTesting
  static int debugTickCount = 0;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

/// Layout constants of the timeline canvas.
class _TimelineMetrics {
  /// Preferred horizontal scale.
  static const double pixelsPerMs = 0.5;

  /// Left/right padding inside the canvas.
  static const double edge = 16.0;

  /// Upper bound of the canvas width. Longer sessions are scaled down
  /// instead of producing a multi-million pixel wide widget.
  static const double maxCanvasWidth = 20000.0;

  /// Idle stretches (no call in flight) longer than this are collapsed.
  static const int idleGapThresholdMs = 2000;

  /// Width, in timeline milliseconds, that a collapsed idle stretch keeps.
  static const int collapsedGapMs = 200;

  /// Upper bound of vertical grid lines drawn.
  static const int maxGridLines = 150;

  static const double rowHeight = 40.0;
}

/// A stretch of real time shown 1:1 (a "busy" span) or collapsed (a gap).
class _Segment {
  _Segment({
    required this.startMs,
    required this.endMs,
    required this.compressedStartMs,
    required this.isGap,
  });

  final int startMs;
  final int endMs;
  final int compressedStartMs;
  final bool isGap;

  int get lengthMs => endMs - startMs;

  int get compressedLengthMs =>
      isGap ? _TimelineMetrics.collapsedGapMs : lengthMs;
}

/// Maps real call offsets (ms since the first call) to canvas positions,
/// collapsing long idle stretches.
class _TimelineAxis {
  _TimelineAxis._(this.segments, this.compressedTotalMs);

  factory _TimelineAxis.build(List<(int start, int end)> intervals) {
    final sorted = [...intervals]..sort((a, b) => a.$1.compareTo(b.$1));
    final spans = <(int, int)>[];
    for (final (start, end) in sorted) {
      if (spans.isNotEmpty &&
          start - spans.last.$2 <= _TimelineMetrics.idleGapThresholdMs) {
        if (end > spans.last.$2) {
          spans[spans.length - 1] = (spans.last.$1, end);
        }
      } else {
        spans.add((start, end));
      }
    }

    final segments = <_Segment>[];
    var compressed = 0;
    for (var i = 0; i < spans.length; i++) {
      if (i > 0) {
        final gap = _Segment(
          startMs: spans[i - 1].$2,
          endMs: spans[i].$1,
          compressedStartMs: compressed,
          isGap: true,
        );
        segments.add(gap);
        compressed += gap.compressedLengthMs;
      }
      final span = _Segment(
        startMs: spans[i].$1,
        endMs: spans[i].$2,
        compressedStartMs: compressed,
        isGap: false,
      );
      segments.add(span);
      compressed += span.compressedLengthMs;
    }
    return _TimelineAxis._(segments, compressed);
  }

  final List<_Segment> segments;
  final int compressedTotalMs;

  /// Position of real offset [ms] on the compressed axis.
  double compressed(int ms) {
    if (segments.isEmpty) {
      return 0;
    }
    if (ms <= segments.first.startMs) {
      return segments.first.compressedStartMs.toDouble();
    }
    // Segments are contiguous and ordered, so binary search the first one
    // that ends at or after [ms].
    var low = 0;
    var high = segments.length - 1;
    if (ms > segments.last.endMs) {
      return compressedTotalMs.toDouble();
    }
    while (low < high) {
      final mid = (low + high) >> 1;
      if (segments[mid].endMs >= ms) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    final segment = segments[low];
    if (!segment.isGap) {
      return segment.compressedStartMs + (ms - segment.startMs).toDouble();
    }
    final fraction = segment.lengthMs == 0
        ? 0.0
        : (ms - segment.startMs) / segment.lengthMs;
    return segment.compressedStartMs +
        fraction * _TimelineMetrics.collapsedGapMs;
  }
}

class _TimelineScreenState extends State<TimelineScreen>
    with AutomaticKeepAliveClientMixin {
  /// Pending calls only need a coarse refresh of their growing bar.
  static const Duration _tickInterval = Duration(milliseconds: 250);

  /// Grid spacings, in ms, from which a spacing is picked.
  static const List<int> _gridSteps = [
    100,
    250,
    500,
    1000,
    2000,
    5000,
    10000,
    30000,
    60000,
    300000,
    600000,
    1800000,
    3600000,
    21600000,
    86400000,
  ];

  Timer? _timer;
  bool _hasLoading = false;
  bool _tickersEnabled = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ticker mode is disabled for routes below the current one (and other
    // hidden subtrees), so this also pauses the refresh while the details
    // page is on top.
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _syncTimer();
  }

  @override
  void didUpdateWidget(TimelineScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      _syncTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Runs the refresh timer only while a call is pending and the timeline is
  /// actually visible.
  void _syncTimer() {
    final shouldRun = _hasLoading && _tickersEnabled && widget.isActive;
    if (shouldRun && _timer == null) {
      _timer = Timer.periodic(_tickInterval, (_) {
        TimelineScreen.debugTickCount++;
        if (mounted) setState(() {});
      });
    } else if (!shouldRun && _timer != null) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _updateTimer(List<NetSightHttpCall> calls) {
    _hasLoading = calls.any((call) => call.loading);
    _syncTimer();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return StreamBuilder<List<NetSightHttpCall>>(
      stream: widget.netsightCore.callsStream,
      builder: (context, AsyncSnapshot<List<NetSightHttpCall>> snapshot) {
        final List<NetSightHttpCall> calls = [...?snapshot.data];
        _updateTimer(calls);

        if (calls.isEmpty) {
          return Center(
            child: Text(context.i18n(TranslationKey.timelineNoCalls)),
          );
        }

        final now = DateTime.now();
        DateTime endOf(NetSightHttpCall call) => call.loading
            ? now
            : (call.response?.time ?? call.createdTime);

        DateTime minTime = calls.first.createdTime;
        for (final call in calls) {
          if (call.createdTime.isBefore(minTime)) {
            minTime = call.createdTime;
          }
        }

        int offsetMs(DateTime time) => time.difference(minTime).inMilliseconds;

        final axis = _TimelineAxis.build([
          for (final call in calls)
            (
              offsetMs(call.createdTime),
              math.max(offsetMs(call.createdTime), offsetMs(endOf(call))),
            ),
        ]);

        final int compressedTotalMs = math.max(axis.compressedTotalMs, 1);
        // Normally 0.5 px/ms; scaled down when that would exceed the width cap.
        final double pixelsPerMs = math.min(
          _TimelineMetrics.pixelsPerMs,
          (_TimelineMetrics.maxCanvasWidth - 2 * _TimelineMetrics.edge) /
              compressedTotalMs,
        );
        final double drawingWidth = math.max(
          MediaQuery.of(context).size.width,
          compressedTotalMs * pixelsPerMs + 2 * _TimelineMetrics.edge,
        );
        final double drawingHeight =
            calls.length * _TimelineMetrics.rowHeight + 40.0;
        final String msUnit = context.i18n(TranslationKey.unitMilliseconds);

        double xOf(int ms) =>
            axis.compressed(ms) * pixelsPerMs + _TimelineMetrics.edge;

        final children = <Widget>[
          ..._buildGrid(axis, xOf, pixelsPerMs, msUnit),
        ];

        // Add call bars
        for (int index = 0; index < calls.length; index++) {
          final call = calls[index];
          final startMs = offsetMs(call.createdTime);
          final int durationMs = endOf(
            call,
          ).difference(call.createdTime).inMilliseconds;
          final double left = xOf(startMs);
          double width = xOf(startMs + math.max(durationMs, 0)) - left;
          if (width < 5.0) {
            width = 5.0;
          }
          final top = index * _TimelineMetrics.rowHeight + 20.0;

          Color barColor = NetSightAppTheme.orange; // pending
          if (!call.loading) {
            final status = call.response?.status;
            if (status != null && status >= 200 && status < 400) {
              barColor = NetSightAppTheme.green;
            } else {
              barColor = NetSightAppTheme.lightRed;
            }
          }
          // The bars are bright brand colors: pick whichever of dark/white
          // text reads better instead of always using white.
          final Color labelColor =
              ThemeData.estimateBrightnessForColor(barColor) ==
                  Brightness.light
              ? Colors.black87
              : NetSightAppTheme.white;

          children.add(
            Positioned(
              left: left,
              top: top,
              width: width,
              height: 30.0,
              child: GestureDetector(
                onTap: () => widget.onListItemPressed(call),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: BorderRadius.circular(4.0),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${call.endpoint} ($durationMs$msUnit)',
                    style: TextStyle(
                      color: labelColor,
                      fontSize: 12.0,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          );
        }

        return InteractiveViewer(
          constrained: false,
          minScale: 0.1,
          maxScale: 5.0,
          child: SizedBox(
            width: drawingWidth,
            height: drawingHeight,
            child: Stack(children: children),
          ),
        );
      },
    );
  }

  /// Grid lines (labelled with real offsets) for the busy spans and a marker
  /// for each collapsed idle stretch. The number of lines is capped.
  List<Widget> _buildGrid(
    _TimelineAxis axis,
    double Function(int ms) xOf,
    double pixelsPerMs,
    String msUnit,
  ) {
    final spans = axis.segments.where((s) => !s.isGap).toList();
    final int busyMs = spans.fold(0, (sum, s) => sum + s.lengthMs);

    // Base spacing follows the busy duration, then widens until the number
    // of lines stays bounded.
    int step = 1000;
    if (busyMs < 500) {
      step = 100;
    } else if (busyMs < 2000) {
      step = 250;
    } else if (busyMs > 10000) {
      step = 5000;
    }
    int stepIndex = _gridSteps.indexOf(step);
    int lineCount(int s) =>
        spans.fold(0, (sum, span) => sum + span.lengthMs ~/ s + 1);
    while (lineCount(step) > _TimelineMetrics.maxGridLines &&
        stepIndex < _gridSteps.length - 1) {
      step = _gridSteps[++stepIndex];
    }

    String label(int ms) =>
        ms < 1000 ? '$ms$msUnit' : ConversionUtils.formatTime(ms);

    final children = <Widget>[];
    var emitted = 0;
    for (final span in spans) {
      var i = (span.startMs / step).ceil() * step;
      if (span == spans.first) {
        i = span.startMs; // Always mark the first call's start.
      }
      for (; i <= span.endMs; i += step) {
        if (++emitted > _TimelineMetrics.maxGridLines) {
          break;
        }
        final double left = xOf(i);
        children.add(
          Positioned(
            left: left,
            top: 0,
            bottom: 0,
            child: Container(
              width: 1,
              color: NetSightAppTheme.grey.withValues(alpha: 0.3),
            ),
          ),
        );
        children.add(
          Positioned(
            left: left + 2.0,
            top: 2.0,
            child: Text(
              label(i),
              style: const TextStyle(color: NetSightAppTheme.grey, fontSize: 10),
            ),
          ),
        );
      }
    }

    for (final gap in axis.segments.where((s) => s.isGap)) {
      final double left = xOf(gap.startMs);
      children.add(
        Positioned(
          left: left,
          top: 0,
          bottom: 0,
          width: _TimelineMetrics.collapsedGapMs * pixelsPerMs,
          child: Container(
            color: NetSightAppTheme.grey.withValues(alpha: 0.12),
            alignment: Alignment.topCenter,
            child: Text(
              '\u22EF ${ConversionUtils.formatTime(gap.lengthMs)}',
              style: const TextStyle(color: NetSightAppTheme.grey, fontSize: 9),
              overflow: TextOverflow.clip,
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
      );
    }
    return children;
  }
}
