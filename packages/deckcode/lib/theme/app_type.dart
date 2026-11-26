import 'dart:ui' show FontVariation;

import 'package:flutter/painting.dart';

/// Bundled typefaces: Libre Caslon for cards and headings, IBM Plex for
/// interface text and agent output.
///
/// Caslon ships as a variable font, so its weight must also be set on the
/// `wght` axis or the engine renders the default instance.
abstract final class AppType {
  /// macOS system faces for symbols the bundled fonts lack (⌘, ⏎, ⇧, arrows).
  static const fallback = ['Apple Symbols', '.AppleSystemUIFont', 'Menlo'];

  static TextStyle serif({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
    bool italic = false,
  }) => TextStyle(
    fontFamily: 'Caslon',
    fontFamilyFallback: fallback,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );

  static TextStyle sans({
    double size = 13,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
    bool italic = false,
  }) => TextStyle(
    fontFamily: 'PlexSans',
    fontFamilyFallback: fallback,
    fontSize: size,
    fontWeight: weight,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );

  static TextStyle mono({
    double size = 12,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: 'PlexMono',
    fontFamilyFallback: fallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}
