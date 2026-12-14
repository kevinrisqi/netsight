import 'package:flutter/material.dart' as flutter_material;
import 'package:material_ui/material_ui.dart';

/// All definitions for theming NetSight.
class NetSightAppTheme {
  static const Color red = Color(0xffff3f34);
  static const Color lightRed = Color(0xffff5e57);
  static const Color green = Color(0xff05c46b);
  static const Color grey = Color(0xff808e9b);
  static const Color orange = Color(0xffffa801);
  static const Color white = Color(0xffffffff);
  static const Color yellow = Color(0xfffeca57);
  static const Color blue = Color(0xff54a0ff);

  /// Returns [color] adjusted for legibility as text on a surface of the
  /// given [brightness].
  ///
  /// The brand accent colors are tuned for dark surfaces. On light surfaces
  /// the pale ones (yellow, orange, blue) become close to invisible as text,
  /// so each maps to a darker shade of the same hue; any other color is
  /// returned unchanged.
  static Color textOn(Brightness brightness, Color color) {
    if (brightness == Brightness.dark) {
      return color;
    }
    return switch (color) {
      yellow => const Color(0xff8a6d00),
      orange => const Color(0xffb35900),
      blue => const Color(0xff1565c0),
      _ => color,
    };
  }

  /// Colors for values, names and links drawn by the JSON/XML tree viewers,
  /// legible on both light and dark surfaces.
  static NetSightViewerColors viewerColors(Brightness brightness) =>
      brightness == Brightness.dark
      ? NetSightViewerColors(
          string: Colors.green[300]!,
          number: Colors.orange[300]!,
          boolean: Colors.blue[300]!,
          muted: Colors.grey[400]!,
          name: Colors.purple[200]!,
          link: Colors.blue[300]!,
        )
      : NetSightViewerColors(
          string: Colors.green[800]!,
          number: const Color(0xffb34700),
          boolean: Colors.blue[800]!,
          muted: Colors.grey[700]!,
          name: Colors.purple[700]!,
          link: Colors.blue[800]!,
        );

  /// Returns general theme data for the given [brightness].
  ///
  /// NetSight keeps its own look exactly as before; only the light/dark
  /// variant of the color scheme follows [brightness]. Callers resolve it
  /// from the host app's theme via [resolveBrightness] so NetSight follows
  /// the app's `themeMode` (light/dark/system) instead of the OS setting.
  static ThemeData getTheme(Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: _getColorScheme(brightness),
      dividerColor: Colors.transparent,
      splashFactory: InkRipple.splashFactory,
      buttonTheme: const ButtonThemeData(
        buttonColor: lightRed,
        textTheme: ButtonTextTheme.primary,
      ),
    );
  }

  /// Returns color scheme based on [brightness].
  static ColorScheme _getColorScheme(Brightness brightness) =>
      brightness == Brightness.dark
      ? const ColorScheme.dark(primary: NetSightAppTheme.lightRed)
      : const ColorScheme.light(primary: NetSightAppTheme.lightRed);

  /// Resolves the brightness NetSight should use for [context].
  ///
  /// Only light/dark is taken from the host app: when a `MaterialApp` (or a
  /// bare `Theme`) ancestor exists, the brightness of the theme the app is
  /// currently applying wins. That theme already reflects the app's
  /// `themeMode` and rebuilds this widget whenever the app theme changes,
  /// so NetSight follows light/dark switches while the inspector is open.
  ///
  /// When no app theme ancestor exists, falls back to
  /// [MediaQuery.maybePlatformBrightnessOf] and finally to the platform
  /// dispatcher's brightness (the OS setting).
  ///
  /// Both material libraries are consulted because a host app may build its
  /// `MaterialApp` from either `package:flutter/material.dart` or
  /// `package:material_ui`. Each library's `Theme.maybeBrightnessOf` falls
  /// back to MediaQuery when it cannot see its own theme, which would mask
  /// the other library's theme, so each lookup is only trusted when that
  /// library actually provides an ancestor `MaterialApp`/`Theme`. The
  /// nearest such ancestor wins.
  static Brightness resolveBrightness(BuildContext context) {
    Brightness? brightness;
    var nearestDistance = -1;

    // The widget-tree walk below must not register build dependencies, so
    // it uses the non-dependent ancestor lookup.
    final flutterDistance = _nearestAncestorDistance(
      context,
      (widget) =>
          widget is flutter_material.MaterialApp ||
          widget is flutter_material.Theme,
    );
    if (flutterDistance >= 0) {
      brightness = flutter_material.Theme.maybeBrightnessOf(context);
      nearestDistance = flutterDistance;
    }

    final materialUiDistance = _nearestAncestorDistance(
      context,
      (widget) => widget is MaterialApp || widget is Theme,
    );
    if (materialUiDistance >= 0 &&
        (nearestDistance < 0 || materialUiDistance < nearestDistance)) {
      brightness = Theme.maybeBrightnessOf(context);
    }

    return brightness ??
        MediaQuery.maybePlatformBrightnessOf(context) ??
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }

  /// Returns how far above [context] the nearest ancestor widget matching
  /// [test] sits, or -1 when there is none. Distances are only compared
  /// between candidates, so the value just needs to grow with height.
  static int _nearestAncestorDistance(
    BuildContext context,
    bool Function(Widget widget) test,
  ) {
    var distance = 0;
    var found = -1;
    context.visitAncestorElements((element) {
      if (test(element.widget)) {
        found = distance;
        return false;
      }
      distance++;
      return true;
    });
    return found;
  }

  /// Return log text color based on diagnostic [level].
  static Color getLogTextColor(BuildContext context, DiagnosticLevel level) =>
      switch (level) {
        DiagnosticLevel.hidden => Colors.grey,
        DiagnosticLevel.fine => Colors.grey,
        DiagnosticLevel.debug => Theme.of(context).colorScheme.onSurface,
        DiagnosticLevel.info => Theme.of(context).colorScheme.onSurface,
        DiagnosticLevel.warning => Colors.orange,
        DiagnosticLevel.hint => Colors.grey,
        DiagnosticLevel.summary => Theme.of(context).colorScheme.onSurface,
        DiagnosticLevel.error => Theme.of(context).colorScheme.error,
        DiagnosticLevel.off => Colors.purple,
      };
}

/// Colors used by the JSON/XML tree viewers. See
/// [NetSightAppTheme.viewerColors].
class NetSightViewerColors {
  const NetSightViewerColors({
    required this.string,
    required this.number,
    required this.boolean,
    required this.muted,
    required this.name,
    required this.link,
  });

  final Color string;
  final Color number;
  final Color boolean;
  final Color muted;
  final Color name;
  final Color link;
}
