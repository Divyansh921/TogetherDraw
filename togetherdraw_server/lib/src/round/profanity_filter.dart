/// Curated in-repo profanity list, matched against whole tokens only.
const Set<String> profanityTokens = {
  'asshole',
  'assholes',
  'bastard',
  'bastards',
  'bitch',
  'bitches',
  'bullshit',
  'cock',
  'crap',
  'cunt',
  'cunts',
  'damn',
  'dick',
  'dicks',
  'douche',
  'fuck',
  'fucked',
  'fucker',
  'fuckers',
  'fucking',
  'fucks',
  'hell',
  'jackass',
  'motherfucker',
  'motherfuckers',
  'piss',
  'prick',
  'pussy',
  'shit',
  'shits',
  'shitty',
  'slut',
  'sluts',
  'twat',
  'whore',
  'whores',
};

final RegExp _tokenPattern = RegExp(r"[A-Za-z0-9]+(?:'[A-Za-z0-9]+)?");

/// Replaces every whole token that appears in [profanityTokens] with
/// asterisks of the same length. Other text and punctuation are preserved.
String maskProfanity(String text) {
  return text.replaceAllMapped(_tokenPattern, (match) {
    final token = match.group(0)!;
    if (profanityTokens.contains(token.toLowerCase())) {
      return '*' * token.length;
    }
    return token;
  });
}

/// Formats a wrong guess for broadcast: profanity is masked first, then the
/// text is capped at [maxLength] characters. Never called for correct guesses.
String sanitizeWrongGuess(String raw, {required int maxLength}) {
  final trimmed = raw.trim();
  final masked = maskProfanity(trimmed);
  if (masked.length <= maxLength) return masked;
  return masked.substring(0, maxLength);
}
