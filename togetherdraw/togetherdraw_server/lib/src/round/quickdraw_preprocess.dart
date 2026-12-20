import 'dart:math' as math;
import 'dart:typed_data';

import 'png_image.dart';

/// A 28x28 Quick, Draw!-style bitmap prepared from a game PNG.
class QuickDrawBitmap {
  const QuickDrawBitmap({
    required this.pixels,
    required this.hasInk,
    required this.inkPixels,
  });

  /// 784 grayscale pixels, row-major, white strokes on black (0..255).
  final Uint8List pixels;

  /// Whether the source PNG had any visible ink pixels.
  final bool hasInk;

  /// Number of visible ink pixels in the source PNG.
  final int inkPixels;
}

/// Converts a white-paper game PNG into the 28x28 bitmap shape the Quick,
/// Draw! model is trained on.
///
/// The ink bounding box is cropped, aspect-preserving scaled to fill a 28x28
/// box and centered. Thin strokes are preserved with max-pooling when
/// downscaling, which matches the crisp 1-pixel strokes of the training data.
QuickDrawBitmap prepareQuickDrawBitmap(Uint8List png) {
  final image = decodePng(png);
  var minX = image.width;
  var minY = image.height;
  var maxX = -1;
  var maxY = -1;
  var inkPixels = 0;

  for (var y = 0; y < image.height; y++) {
    final rowStart = y * image.width;
    for (var x = 0; x < image.width; x++) {
      final index = rowStart + x;
      if (!isVisibleInkPixel(image, index)) continue;
      inkPixels++;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }

  final pixels = Uint8List(784);
  if (inkPixels == 0) {
    return QuickDrawBitmap(
      pixels: pixels,
      hasInk: false,
      inkPixels: 0,
    );
  }

  const side = 28;
  final bboxWidth = maxX - minX + 1;
  final bboxHeight = maxY - minY + 1;
  final scale = side / math.max(bboxWidth, bboxHeight);
  final scaledWidth = bboxWidth * scale;
  final scaledHeight = bboxHeight * scale;
  final offsetX = (side - scaledWidth) / 2;
  final offsetY = (side - scaledHeight) / 2;

  if (scale <= 1.0) {
    // Project each source ink pixel into the output cell it covers; keep the
    // strongest ink value so one-pixel-wide lines survive downscaling.
    for (var sy = minY; sy <= maxY; sy++) {
      for (var sx = minX; sx <= maxX; sx++) {
        final intensity = _inkIntensity(image, sx, sy);
        if (intensity <= 0) continue;
        final ox = (offsetX + (sx + 0.5 - minX) * scale).floor();
        final oy = (offsetY + (sy + 0.5 - minY) * scale).floor();
        if (ox < 0 || ox >= side || oy < 0 || oy >= side) continue;
        final value = (intensity * 255).round();
        final outIndex = oy * side + ox;
        if (value > pixels[outIndex]) pixels[outIndex] = value;
      }
    }
  } else {
    // Upscale small inputs with bilinear sampling instead of leaving gaps.
    for (var oy = 0; oy < side; oy++) {
      for (var ox = 0; ox < side; ox++) {
        final sourceX = minX + (ox + 0.5 - offsetX) / scale - 0.5;
        final sourceY = minY + (oy + 0.5 - offsetY) / scale - 0.5;
        final value = _sampleBilinear(image, sourceX, sourceY);
        pixels[oy * side + ox] = (value * 255).round().clamp(0, 255);
      }
    }
  }

  return QuickDrawBitmap(
    pixels: pixels,
    hasInk: true,
    inkPixels: inkPixels,
  );
}

double _inkIntensity(DecodedPng image, int x, int y) {
  final index = y * image.width + x;
  final alpha = image.alphaAt(index) / 255.0;
  if (alpha <= 0) return 0;
  final darkest = math.min(
    image.redAt(index),
    math.min(image.greenAt(index), image.blueAt(index)),
  );
  final darkness = 1.0 - darkest / 255.0;
  return (darkness * alpha).clamp(0.0, 1.0).toDouble();
}

double _sampleBilinear(DecodedPng image, double x, double y) {
  final x0 = x.floor();
  final y0 = y.floor();
  final fx = x - x0;
  final fy = y - y0;

  double sample(int sx, int sy) {
    if (sx < 0 || sx >= image.width || sy < 0 || sy >= image.height) {
      return 0;
    }
    return _inkIntensity(image, sx, sy);
  }

  final top = sample(x0, y0) * (1 - fx) + sample(x0 + 1, y0) * fx;
  final bottom = sample(x0, y0 + 1) * (1 - fx) + sample(x0 + 1, y0 + 1) * fx;
  return top * (1 - fy) + bottom * fy;
}
