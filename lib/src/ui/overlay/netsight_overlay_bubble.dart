import 'dart:math' as math;

import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/services/storage/netsight_storage.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/ui/common/theme.dart';
import 'package:flutter/material.dart';

/// Draggable floating overlay bubble displaying live NetSight statistics.
/// Styled to match the NetSight HTTP Inspector design language.
/// Stays hidden until at least one HTTP call is recorded, unless [showWhenEmpty] is set.
class NetSightOverlayBubble extends StatefulWidget {
  final Stream<List<NetSightHttpCall>> callsStream;
  final NetSightStorage storage;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  /// Whether the bubble is shown before any call is recorded.
  final bool showWhenEmpty;

  const NetSightOverlayBubble({
    super.key,
    required this.callsStream,
    required this.storage,
    required this.onTap,
    required this.onDismiss,
    this.showWhenEmpty = false,
  });

  /// Smallest comfortable touch target edge (Material / WCAG guidance).
  static const double minTapTarget = 48;

  /// Last position the user dragged the bubble to. The bubble widget is torn
  /// down while the inspector is open, so this lives outside the State to let
  /// it reappear where it was left.
  static Offset? _lastOffset;

  /// Forgets the remembered position (tests, or an explicit reset).
  @visibleForTesting
  static void resetRememberedPosition() => _lastOffset = null;

  @override
  State<NetSightOverlayBubble> createState() => _NetSightOverlayBubbleState();
}

class _NetSightOverlayBubbleState extends State<NetSightOverlayBubble> {
  Offset _offset = const Offset(16, 96);
  bool _isInitialized = false;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenSize = mediaQuery.size;
    final padding = mediaQuery.padding;

    // Constrain position within screen safe area bounds.
    if (!_isInitialized) {
      _offset =
          NetSightOverlayBubble._lastOffset ??
          Offset(screenSize.width - 150, padding.top + 60);
      _isInitialized = true;
    }
    final double minX = padding.left + 8;
    final double maxX = math.max(minX, screenSize.width - padding.right - 90);
    final double minY = padding.top + 8;
    final double maxY = math.max(minY, screenSize.height - padding.bottom - 56);
    _offset = Offset(_offset.dx.clamp(minX, maxX), _offset.dy.clamp(minY, maxY));

    return Positioned(
      left: _offset.dx,
      top: _offset.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _offset += details.delta;
            NetSightOverlayBubble._lastOffset = _offset;
          });
        },
        child: StreamBuilder<List<NetSightHttpCall>>(
          stream: widget.callsStream,
          builder: (context, snapshot) {
            final stats = widget.storage.getStats();

            // Only show the bubble when at least one call has been recorded.
            if (stats.total == 0 && !widget.showWhenEmpty) {
              return const SizedBox.shrink();
            }

            final hasSuccesses = stats.successes > 0;
            final hasRedirects = stats.redirects > 0;
            final hasErrors = stats.errors > 0;
            final isLoading = stats.loading > 0;

            final pill = Material(
              color: Colors.transparent,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: widget.onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // NetSight brand emblem
                        Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            color: NetSightAppTheme.lightRed,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.search,
                            size: 12,
                            color: NetSightAppTheme.white,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${stats.total}',
                          style: const TextStyle(
                            color: NetSightAppTheme.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (isLoading) ...[
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 10,
                                height: 10,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    NetSightAppTheme.orange,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${stats.loading}',
                                style: const TextStyle(
                                  color: NetSightAppTheme.orange,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (hasSuccesses) ...[
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check,
                                size: 13,
                                color: NetSightAppTheme.green,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${stats.successes}',
                                style: const TextStyle(
                                  color: NetSightAppTheme.green,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (hasRedirects) ...[
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.alt_route,
                                size: 13,
                                color: NetSightAppTheme.orange,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${stats.redirects}',
                                style: const TextStyle(
                                  color: NetSightAppTheme.orange,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (hasErrors) ...[
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 13,
                                color: NetSightAppTheme.red,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${stats.errors}',
                                style: const TextStyle(
                                  color: NetSightAppTheme.red,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );

            // The pill is visually small; the invisible surrounding box
            // keeps the touch target at least 48x48 and announces the
            // bubble as a labelled button to screen readers.
            return Semantics(
              button: true,
              label: context.i18n(TranslationKey.overlayBubbleLabel),
              value: '${stats.total}',
              onTap: widget.onTap,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                child: ConstrainedBox(
                  key: const ValueKey('netsight-overlay-hit-area'),
                  constraints: const BoxConstraints(
                    minWidth: NetSightOverlayBubble.minTapTarget,
                    minHeight: NetSightOverlayBubble.minTapTarget,
                  ),
                  child: Center(child: pill),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
