import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

import 'png_validation.dart';

/// A decoded, non-interlaced 8-bit PNG image in RGBA byte order.
class DecodedPng {
  const DecodedPng({
    required this.width,
    required this.height,
    required this.rgba,
  });

  final int width;
  final int height;

  /// Four bytes per pixel: red, green, blue, alpha.
  final Uint8List rgba;

  int get pixelCount => width * height;

  int redAt(int index) => rgba[index * 4];
  int greenAt(int index) => rgba[index * 4 + 1];
  int blueAt(int index) => rgba[index * 4 + 2];
  int alphaAt(int index) => rgba[index * 4 + 3];
}

/// Maximum decoded edge accepted from an uploaded PNG.
const int maxDecodedPngDimension = 4096;

/// Whether pixel [index] is visibly different from a white (or transparent)
/// paper background. All player palette colors satisfy this test.
bool isVisibleInkPixel(DecodedPng image, int index) {
  if (image.alphaAt(index) < 16) return false;
  return image.redAt(index) < 245 ||
      image.greenAt(index) < 245 ||
      image.blueAt(index) < 245;
}

/// Counts pixels that differ visibly from the white paper background.
int countVisibleInkPixels(DecodedPng image) {
  var count = 0;
  for (var i = 0; i < image.pixelCount; i++) {
    if (isVisibleInkPixel(image, i)) count++;
  }
  return count;
}

/// Decodes a standard non-interlaced 8-bit PNG (color types 0, 2, 3, 4, 6).
///
/// Throws [FormatException] for malformed, truncated or unsupported images so
/// callers can fall back gracefully instead of crashing a game.
DecodedPng decodePng(Uint8List bytes) {
  if (!hasPngSignature(bytes)) {
    throw const FormatException('Missing PNG signature.');
  }
  final data = ByteData.sublistView(bytes);
  var offset = 8;

  int? width;
  int? height;
  int? bitDepth;
  int? colorType;
  final idat = BytesBuilder(copy: false);
  var palette = <int>[];
  var paletteAlpha = <int>[];

  while (offset + 12 <= bytes.length) {
    final length = data.getUint32(offset);
    offset += 4;
    final type = String.fromCharCodes(bytes, offset, offset + 4);
    offset += 4;
    if (length > bytes.length - offset - 4) {
      throw const FormatException('Truncated PNG chunk.');
    }
    final chunkEnd = offset + length;
    switch (type) {
      case 'IHDR':
        if (length != 13) {
          throw const FormatException('Invalid IHDR chunk.');
        }
        width = data.getUint32(offset);
        height = data.getUint32(offset + 4);
        bitDepth = bytes[offset + 8];
        colorType = bytes[offset + 9];
        final compression = bytes[offset + 10];
        final filter = bytes[offset + 11];
        final interlace = bytes[offset + 12];
        if (width == 0 ||
            height == 0 ||
            width > maxDecodedPngDimension ||
            height > maxDecodedPngDimension) {
          throw const FormatException('Invalid PNG dimensions.');
        }
        if (bitDepth != 8 ||
            compression != 0 ||
            filter != 0 ||
            interlace != 0) {
          throw const FormatException('Unsupported PNG format.');
        }
        if (colorType != 0 &&
            colorType != 2 &&
            colorType != 3 &&
            colorType != 4 &&
            colorType != 6) {
          throw const FormatException('Unsupported PNG color type.');
        }
      case 'PLTE':
        if (length % 3 != 0) {
          throw const FormatException('Invalid PLTE chunk.');
        }
        palette = List<int>.of(bytes.sublist(offset, chunkEnd));
      case 'tRNS':
        paletteAlpha = List<int>.of(bytes.sublist(offset, chunkEnd));
      case 'IDAT':
        idat.add(Uint8List.sublistView(bytes, offset, chunkEnd));
      case 'IEND':
        offset = chunkEnd + 4;
        // Stop parsing; trailing chunks are ignored.
        offset = bytes.length;
      default:
        // Ancillary chunks are ignored.
        break;
    }
    if (offset == bytes.length) break;
    offset = chunkEnd + 4;
  }

  if (width == null ||
      height == null ||
      bitDepth == null ||
      colorType == null ||
      idat.length == 0) {
    throw const FormatException('Incomplete PNG file.');
  }
  if (colorType == 3 && palette.isEmpty) {
    throw const FormatException('Palette PNG is missing PLTE.');
  }

  final int bytesPerPixel;
  switch (colorType) {
    case 0:
      bytesPerPixel = 1;
    case 2:
      bytesPerPixel = 3;
    case 3:
      bytesPerPixel = 1;
    case 4:
      bytesPerPixel = 2;
    default:
      bytesPerPixel = 4;
  }

  final List<int> decompressed;
  try {
    decompressed = ZLibCodec().decode(idat.toBytes());
  } catch (_) {
    throw const FormatException('PNG data is not valid zlib.');
  }
  final stride = width * bytesPerPixel;
  final expected = height * (stride + 1);
  if (decompressed.length < expected) {
    throw const FormatException('PNG image data is truncated.');
  }

  final previous = Uint8List(stride);
  final current = Uint8List(stride);
  final rgba = Uint8List(width * height * 4);

  for (var y = 0; y < height; y++) {
    final rowStart = y * (stride + 1);
    final filterType = decompressed[rowStart];
    for (var x = 0; x < stride; x++) {
      final raw = decompressed[rowStart + 1 + x];
      final left = x >= bytesPerPixel ? current[x - bytesPerPixel] : 0;
      final up = previous[x];
      final upperLeft = x >= bytesPerPixel ? previous[x - bytesPerPixel] : 0;
      final int reconstructed;
      switch (filterType) {
        case 0:
          reconstructed = raw;
        case 1:
          reconstructed = raw + left;
        case 2:
          reconstructed = raw + up;
        case 3:
          reconstructed = raw + ((left + up) >> 1);
        case 4:
          reconstructed = raw + _paeth(left, up, upperLeft);
        default:
          throw const FormatException('Unknown PNG filter type.');
      }
      current[x] = reconstructed & 0xFF;
    }

    final outRow = y * width * 4;
    for (var x = 0; x < width; x++) {
      final out = outRow + x * 4;
      switch (colorType) {
        case 0:
          final gray = current[x];
          rgba[out] = gray;
          rgba[out + 1] = gray;
          rgba[out + 2] = gray;
          rgba[out + 3] = 255;
        case 2:
          final i = x * 3;
          rgba[out] = current[i];
          rgba[out + 1] = current[i + 1];
          rgba[out + 2] = current[i + 2];
          rgba[out + 3] = 255;
        case 3:
          final paletteIndex = current[x];
          final p = paletteIndex * 3;
          if (p + 2 >= palette.length) {
            throw const FormatException('PNG palette index out of range.');
          }
          rgba[out] = palette[p];
          rgba[out + 1] = palette[p + 1];
          rgba[out + 2] = palette[p + 2];
          rgba[out + 3] = paletteIndex < paletteAlpha.length
              ? paletteAlpha[paletteIndex]
              : 255;
        case 4:
          final i = x * 2;
          final gray = current[i];
          rgba[out] = gray;
          rgba[out + 1] = gray;
          rgba[out + 2] = gray;
          rgba[out + 3] = current[i + 1];
        default:
          final i = x * 4;
          rgba[out] = current[i];
          rgba[out + 1] = current[i + 1];
          rgba[out + 2] = current[i + 2];
          rgba[out + 3] = current[i + 3];
      }
    }
    previous.setAll(0, current);
  }

  return DecodedPng(width: width, height: height, rgba: rgba);
}

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs();
  final pb = (p - b).abs();
  final pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}
