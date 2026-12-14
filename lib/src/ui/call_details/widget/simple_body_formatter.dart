import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/src/model/translation.dart';
import 'package:netsight/src/ui/common/context_ext.dart';
import 'package:netsight/src/utils/netsight_copy_utils.dart';
import 'package:netsight/src/utils/netsight_json_prettier.dart';

/// Pretty-printed body text plus its classification.
typedef FormattedBody = (String text, NetSightSimpleBodyKind kind);

/// Pretty-prints raw Simple-view [raw] text and classifies the result.
///
/// Top-level so it can be handed to `compute`: both the pretty-printing and
/// the JSON sniff (`jsonDecode`) of large bodies run off the UI thread.
FormattedBody formatSimpleBody(String raw) {
  final text = prettyPrintSimpleText(raw);
  return (text, NetSightCopyUtils.simpleBodyKindForText(text));
}

/// Pretty-prints [body] (any decoded body type) for the Detail view.
///
/// Top-level so it can be handed to `compute`. The kind is only a coarse
/// empty/non-empty marker; Detail view picks its widgets from the body.
FormattedBody formatDetailBody(dynamic body) {
  final text = NetSightJsonPrettier.prettyBody(body);
  return (
    text,
    text.isEmpty ? NetSightSimpleBodyKind.none : NetSightSimpleBodyKind.text,
  );
}

/// Whether formatting [body] is expensive enough to move off the UI thread.
///
/// Strings are judged by length; decoded Maps/Lists by a bounded walk of
/// their nodes so the check itself stays cheap.
bool bodyNeedsAsyncFormatting(dynamic body) {
  if (body is String) {
    return simpleTextNeedsAsyncFormatting(body);
  }
  if (body is Map || body is List) {
    return _exceedsNodeBudget(body, kNetSightSimpleAsyncThreshold ~/ 10);
  }
  return false;
}

bool _exceedsNodeBudget(Object root, int budget) {
  var visited = 0;
  final stack = <Object?>[root];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    if (++visited > budget) {
      return true;
    }
    if (node is Map) {
      stack.addAll(node.values);
    } else if (node is List) {
      // Primitive lists (e.g. bytes) count by length without a walk.
      visited += node.length;
      if (visited > budget) {
        return true;
      }
      for (final element in node) {
        if (element is Map || element is List) {
          stack.add(element);
        }
      }
    }
  }
  return false;
}

/// Text to show for a body in plain (non-JSON) Detail rendering.
String bodyDisplayText(BuildContext context, dynamic body, String formatted) {
  if (body is Stream) {
    return 'Stream';
  }
  if (formatted.isEmpty) {
    return context.i18n(TranslationKey.callRequestBodyEmpty);
  }
  return formatted;
}

/// Memoizes formatted body text keyed by a content fingerprint.
///
/// [resolve] is cheap to call from `build`: it does nothing while the
/// fingerprint equals the last one, whether that formatting already
/// finished or is still in flight on an isolate. A new fingerprint restarts
/// formatting and invalidates any in-flight result.
class FormattedBodyMemo<I> {
  FormattedBodyMemo({required this.onChanged});

  /// Called after an async format finishes (never after [dispose]).
  final VoidCallback onChanged;

  /// Test hook: number of `compute` formats started.
  @visibleForTesting
  static int debugComputeCount = 0;

  Object? _fingerprint;
  bool _hasFingerprint = false;
  String _text = '';
  NetSightSimpleBodyKind _kind = NetSightSimpleBodyKind.none;
  bool _formatting = false;
  int _generation = 0;

  /// Formatted text; empty while [isFormatting].
  String get text => _text;

  /// Classification of [text].
  NetSightSimpleBodyKind get kind => _kind;

  /// True while an off-thread format is in flight.
  bool get isFormatting => _formatting;

  void resolve({
    required Object? fingerprint,
    required I Function() input,
    required FormattedBody Function(I) format,
    bool Function(I)? needsAsync,
  }) {
    if (_hasFingerprint && _fingerprint == fingerprint) {
      return;
    }
    _fingerprint = fingerprint;
    _hasFingerprint = true;
    final generation = ++_generation;
    final value = input();

    if (needsAsync == null || !needsAsync(value)) {
      final result = format(value);
      _text = result.$1;
      _kind = result.$2;
      _formatting = false;
      return;
    }

    _text = '';
    _kind = NetSightSimpleBodyKind.none;
    _formatting = true;
    debugComputeCount++;
    compute<I, FormattedBody>(format, value)
        .then((result) {
          if (generation != _generation) {
            return;
          }
          _text = result.$1;
          _kind = result.$2;
          _formatting = false;
          onChanged();
        })
        .catchError((Object _) {
          if (generation != _generation) {
            return;
          }
          final fallback = value is String ? value : '$value';
          _text = fallback;
          _kind = fallback.isEmpty
              ? NetSightSimpleBodyKind.none
              : NetSightSimpleBodyKind.text;
          _formatting = false;
          onChanged();
        });
  }

  /// Invalidates any in-flight format; [onChanged] is not called afterwards.
  void dispose() {
    _generation++;
  }
}

/// Whether [body] is raw binary data (as opposed to decoded JSON/text).
///
/// Decoded JSON arrays are `List<dynamic>`, so a `List<int>` (including
/// `Uint8List`) is the byte-buffer shape Dio produces for binary responses.
bool bodyLooksLikeBytes(dynamic body) => body is Uint8List || body is List<int>;

/// Whether [body] can be shown as text even though its content-type header
/// says nothing (or something unhelpful) about it.
///
/// Decoded Maps/Lists count as JSON, strings count when they look printable,
/// bytes never do.
bool bodyLooksLikeText(dynamic body) {
  if (body == null || body is Stream || bodyLooksLikeBytes(body)) {
    return false;
  }
  if (body is Map || body is List || body is num || body is bool) {
    return true;
  }
  if (body is String) {
    return _looksPrintable(body);
  }
  return false;
}

bool _looksPrintable(String text) {
  final sample = text.length > 4096 ? text.substring(0, 4096) : text;
  var replacement = 0;
  for (final unit in sample.codeUnits) {
    if (unit == 0xFFFD) {
      replacement++;
    } else if (unit < 0x20 && unit != 0x09 && unit != 0x0A && unit != 0x0D) {
      return false;
    }
  }
  return replacement * 10 <= sample.length;
}
