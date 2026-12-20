import 'dart:io';
import 'dart:typed_data';

/// Finds a file stored under the server package's `assets/` directory.
///
/// The server can be started from the server package directory, from the
/// workspace root, or from a test runner whose script lives below the package.
/// We therefore check the current directory and a few parents, plus the
/// directory of [Platform.script], and never rely on a single working
/// directory.
File findServerAsset(String relativePath) {
  final normalized = relativePath.replaceAll('\\', '/');
  final checked = <String>{};

  File? probe(Directory directory) {
    for (final prefix in [normalized, 'togetherdraw_server/$normalized']) {
      final path =
          '${directory.path}${Platform.pathSeparator}'
          '${prefix.replaceAll('/', Platform.pathSeparator)}';
      if (!checked.add(path)) continue;
      final file = File(path);
      if (file.existsSync()) return file;
    }
    return null;
  }

  Directory? directory = Directory.current.absolute;
  for (var depth = 0; depth < 8 && directory != null; depth++) {
    final found = probe(directory);
    if (found != null) return found;
    final parent = directory.parent;
    if (parent.path == directory.path) break;
    directory = parent;
  }

  try {
    directory = File.fromUri(Platform.script).parent.absolute;
    for (var depth = 0; depth < 8 && directory != null; depth++) {
      final found = probe(directory);
      if (found != null) return found;
      final parent = directory.parent;
      if (parent.path == directory.path) break;
      directory = parent;
    }
  } on UnsupportedError {
    // Platform.script may not be a file URI on every embedding.
  }

  throw StateError('Server asset "$relativePath" was not found.');
}

Uint8List loadServerAssetBytes(String relativePath) =>
    findServerAsset(relativePath).readAsBytesSync();

String loadServerAssetString(String relativePath) =>
    findServerAsset(relativePath).readAsStringSync();
