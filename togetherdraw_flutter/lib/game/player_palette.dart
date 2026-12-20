import 'dart:ui' show Color;

/// Distinct opaque colors used as per-player tints on the shared canvas and in
/// the final artwork. Each player gets one index from this palette on join.
///
/// Kept in sync with `togetherdraw_server/lib/src/round/player_palette.dart`.
const List<int> playerTintPaletteArgb = [
  0xFFE53935, // red
  0xFF1E88E5, // blue
  0xFF43A047, // green
  0xFFFB8C00, // orange
  0xFF8E24AA, // purple
  0xFF00897B, // teal
  0xFFD81B60, // pink
  0xFF6D4C41, // brown
  0xFF3949AB, // indigo
  0xFF7CB342, // lime
  0xFF00ACC1, // cyan
  0xFFF4511E, // deep orange
];

/// Number of distinct player tints (one per possible room member).
int get playerTintCount => playerTintPaletteArgb.length;

/// Color for [tintIndex], wrapping around the palette.
Color playerTintColor(int tintIndex) =>
    Color(playerTintPaletteArgb[tintIndex % playerTintPaletteArgb.length]);
