import 'dart:io' show ZLibCodec;
import 'dart:math' as math;
import 'dart:typed_data';

import '../generated/protocol.dart';
import 'player_palette.dart';

/// Hard upper bound for the final artwork in either dimension.
const int finalArtworkMaxDimension = 512;

/// Default byte cap for the final artwork PNG (256 KiB).
const int finalArtworkMaxBytes = 256 * 1024;

/// A rendered final artwork image.
class RenderedArtwork {
  const RenderedArtwork({
    required this.png,
    required this.width,
    required this.height,
  });

  /// PNG-encoded, opaque (white background) square image.
  final Uint8List png;

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;
}

/// Renders [strokes] to an opaque white square PNG on the server.
///
/// The output is at most [finalArtworkMaxDimension] pixels per side and is
/// scaled down until the PNG fits [maxBytes]. Strokes are painted in list
/// order with the same quadratic-curve smoothing the apps use on screen; pen
/// strokes use the author's player tint and eraser strokes paint white.
RenderedArtwork renderFinalArtwork(
  List<CanvasStroke> strokes, {
  int maxDimension = finalArtworkMaxDimension,
  int maxBytes = finalArtworkMaxBytes,
}) {
  var dimension = maxDimension.clamp(1, finalArtworkMaxDimension);
  while (true) {
    final png = _encodePng(_rasterize(strokes, dimension), dimension);
    if (png.length <= maxBytes || dimension == 1) {
      return RenderedArtwork(png: png, width: dimension, height: dimension);
    }
    final next = (dimension * 0.75).floor();
    dimension = next < 1 ? 1 : next;
  }
}

const int _curveSteps = 8;

Uint8List _rasterize(List<CanvasStroke> strokes, int size) {
  final pixelCount = size * size * 3;
  final pixels = Uint8List(pixelCount)..fillRange(0, pixelCount, 255);
  final side = size.toDouble();

  for (final stroke in strokes) {
    if (stroke.points.isEmpty) continue;
    final argb = stroke.tool == StrokeTool.eraser
        ? 0xFFFFFFFF
        : playerTintArgb(stroke.tintIndex);
    final red = (argb >> 16) & 0xFF;
    final green = (argb >> 8) & 0xFF;
    final blue = argb & 0xFF;
    final halfWidth = stroke.width * side / 2;
    if (halfWidth <= 0) continue;

    final path = _flattenStroke(stroke.points, side);
    if (path.length == 1) {
      _paintCapsule(
        pixels,
        size,
        path[0].x,
        path[0].y,
        path[0].x,
        path[0].y,
        halfWidth,
        red,
        green,
        blue,
      );
      continue;
    }
    for (var i = 1; i < path.length; i++) {
      final a = path[i - 1];
      final b = path[i];
      if (a.x == b.x && a.y == b.y) continue;
      _paintCapsule(
        pixels,
        size,
        a.x,
        a.y,
        b.x,
        b.y,
        halfWidth,
        red,
        green,
        blue,
      );
    }
  }
  return pixels;
}

/// Flattens raw normalized points into a polyline of pixel-space vertices,
/// mirroring the quadratic smoothing used by the Flutter canvas painter:
/// each interior point is a control point and curves meet at segment midpoints.
List<_Vec> _flattenStroke(List<StrokePoint> points, double side) {
  final pts = [
    for (final p in points)
      _Vec(p.x.clamp(0.0, 1.0) * side, p.y.clamp(0.0, 1.0) * side),
  ];
  if (pts.length <= 2) return pts;

  final out = <_Vec>[pts.first];
  var current = pts.first;
  for (var i = 1; i < pts.length - 1; i++) {
    final control = pts[i];
    final next = pts[i + 1];
    final mid = _Vec((control.x + next.x) / 2, (control.y + next.y) / 2);
    for (var step = 1; step <= _curveSteps; step++) {
      final t = step / _curveSteps;
      final mt = 1 - t;
      out.add(
        _Vec(
          mt * mt * current.x + 2 * mt * t * control.x + t * t * mid.x,
          mt * mt * current.y + 2 * mt * t * control.y + t * t * mid.y,
        ),
      );
    }
    current = mid;
  }
  out.add(pts.last);
  return out;
}

class _Vec {
  const _Vec(this.x, this.y);

  final double x;
  final double y;
}

/// Anti-aliased round-capped segment: every pixel within [radius] of the
/// segment is covered, with a one-pixel soft edge.
void _paintCapsule(
  Uint8List pixels,
  int size,
  double ax,
  double ay,
  double bx,
  double by,
  double radius,
  int red,
  int green,
  int blue,
) {
  final minX = math.max(0, (math.min(ax, bx) - radius - 1).floor());
  final maxX = math.min(size - 1, (math.max(ax, bx) + radius + 1).ceil());
  final minY = math.max(0, (math.min(ay, by) - radius - 1).floor());
  final maxY = math.min(size - 1, (math.max(ay, by) + radius + 1).ceil());
  if (minX > maxX || minY > maxY) return;

  final abx = bx - ax;
  final aby = by - ay;
  final abLenSq = abx * abx + aby * aby;

  for (var y = minY; y <= maxY; y++) {
    final py = y + 0.5;
    for (var x = minX; x <= maxX; x++) {
      final px = x + 0.5;
      var t = 0.0;
      if (abLenSq > 0) {
        t = (((px - ax) * abx + (py - ay) * aby) / abLenSq).clamp(0.0, 1.0);
      }
      final dx = px - (ax + abx * t);
      final dy = py - (ay + aby * t);
      final coverage = (radius + 0.5 - math.sqrt(dx * dx + dy * dy)).clamp(
        0.0,
        1.0,
      );
      if (coverage <= 0) continue;

      final index = (y * size + x) * 3;
      if (coverage >= 1) {
        pixels[index] = red;
        pixels[index + 1] = green;
        pixels[index + 2] = blue;
      } else {
        final inverse = 1 - coverage;
        pixels[index] = (red * coverage + pixels[index] * inverse)
            .round()
            .clamp(0, 255);
        pixels[index + 1] = (green * coverage + pixels[index + 1] * inverse)
            .round()
            .clamp(0, 255);
        pixels[index + 2] = (blue * coverage + pixels[index + 2] * inverse)
            .round()
            .clamp(0, 255);
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Minimal PNG encoder (8-bit RGB, filter type 0)
// ---------------------------------------------------------------------------

const List<int> _pngSignature = [137, 80, 78, 71, 13, 10, 26, 10];

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> first, List<int> second) {
  var crc = 0xFFFFFFFF;
  for (final byte in first) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  for (final byte in second) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

void _writeChunk(BytesBuilder out, String type, List<int> data) {
  final typeBytes = type.codeUnits;
  final length = ByteData(4)..setUint32(0, data.length);
  out.add(length.buffer.asUint8List());
  out.add(typeBytes);
  out.add(data);
  final crc = ByteData(4)..setUint32(0, _crc32(typeBytes, data));
  out.add(crc.buffer.asUint8List());
}

Uint8List _encodePng(Uint8List rgb, int size) {
  final stride = size * 3;
  final raw = Uint8List((stride + 1) * size);
  for (var y = 0; y < size; y++) {
    final rowStart = y * (stride + 1);
    raw[rowStart] = 0; // filter type: None
    raw.setRange(rowStart + 1, rowStart + 1 + stride, rgb, y * stride);
  }
  final compressed = ZLibCodec(level: 6).encode(raw);

  final header = ByteData(13)
    ..setUint32(0, size)
    ..setUint32(4, size)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 2) // color type: truecolor RGB
    ..setUint8(10, 0) // compression method
    ..setUint8(11, 0) // filter method
    ..setUint8(12, 0); // interlace method

  final out = BytesBuilder(copy: false);
  out.add(_pngSignature);
  _writeChunk(
    out,
    'IHDR',
    header.buffer.asUint8List(header.offsetInBytes, header.lengthInBytes),
  );
  _writeChunk(out, 'IDAT', compressed);
  _writeChunk(out, 'IEND', const <int>[]);
  return out.toBytes();
}
