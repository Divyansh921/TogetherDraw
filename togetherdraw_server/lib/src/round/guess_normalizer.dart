/// Normalizes a guess or secret word for server-side comparison:
/// trim, lowercase, strip accents, turn punctuation into spaces and collapse
/// runs of whitespace.
String normalizeGuess(String input) {
  final lowered = input.trim().toLowerCase();
  final stripped = _stripAccents(lowered).replaceAll(_combiningMarks, '');
  final spaced = stripped.replaceAll(_punctuation, ' ');
  return spaced.replaceAll(_whitespace, ' ').trim();
}

final RegExp _combiningMarks = RegExp(r'\p{M}+', unicode: true);
final RegExp _punctuation = RegExp(r'[^\p{L}\p{N}\s]+', unicode: true);
final RegExp _whitespace = RegExp(r'\s+', unicode: true);

/// Lowercases and removes common Latin diacritics without adding a package.
String _stripAccents(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final replacement = _accentMap[rune];
    if (replacement != null) {
      buffer.write(replacement);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

const Map<int, String> _accentMap = {
  0x00E0: 'a',
  0x00E1: 'a',
  0x00E2: 'a',
  0x00E3: 'a',
  0x00E4: 'a',
  0x00E5: 'a',
  0x0101: 'a',
  0x0103: 'a',
  0x0105: 'a',
  0x00E7: 'c',
  0x0107: 'c',
  0x0109: 'c',
  0x010B: 'c',
  0x010D: 'c',
  0x00E8: 'e',
  0x00E9: 'e',
  0x00EA: 'e',
  0x00EB: 'e',
  0x0113: 'e',
  0x0115: 'e',
  0x0117: 'e',
  0x0119: 'e',
  0x011B: 'e',
  0x011D: 'g',
  0x011F: 'g',
  0x0121: 'g',
  0x0123: 'g',
  0x00EC: 'i',
  0x00ED: 'i',
  0x00EE: 'i',
  0x00EF: 'i',
  0x0129: 'i',
  0x012B: 'i',
  0x012D: 'i',
  0x012F: 'i',
  0x0131: 'i',
  0x0142: 'l',
  0x0144: 'n',
  0x0146: 'n',
  0x0148: 'n',
  0x00F1: 'n',
  0x00F2: 'o',
  0x00F3: 'o',
  0x00F4: 'o',
  0x00F5: 'o',
  0x00F6: 'o',
  0x00F8: 'o',
  0x014D: 'o',
  0x014F: 'o',
  0x0151: 'o',
  0x0155: 'r',
  0x0157: 'r',
  0x0159: 'r',
  0x015B: 's',
  0x015D: 's',
  0x015F: 's',
  0x0161: 's',
  0x0163: 't',
  0x0165: 't',
  0x0167: 't',
  0x00F9: 'u',
  0x00FA: 'u',
  0x00FB: 'u',
  0x00FC: 'u',
  0x0169: 'u',
  0x016B: 'u',
  0x016D: 'u',
  0x016F: 'u',
  0x0171: 'u',
  0x0173: 'u',
  0x00FD: 'y',
  0x00FF: 'y',
  0x0177: 'y',
  0x017A: 'z',
  0x017C: 'z',
  0x017E: 'z',
};
