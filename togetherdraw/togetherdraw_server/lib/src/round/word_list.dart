import 'dart:convert';
import 'dart:math';

import 'server_asset.dart';

/// Default server-side asset holding the curated word list.
const String wordListAssetPath = 'assets/words.json';

/// One drawable word with its category and difficulty metadata.
class WordEntry {
  const WordEntry({
    required this.word,
    required this.category,
    required this.difficulty,
  });

  factory WordEntry.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Each word entry must be a JSON object.');
    }
    final word = json['word'];
    final category = json['category'];
    final difficulty = json['difficulty'];
    if (word is! String ||
        word.trim().isEmpty ||
        word != word.trim() ||
        RegExp(r'\s{2,}').hasMatch(word) ||
        RegExp(r'[\u0000-\u001F\u007F]').hasMatch(word)) {
      throw const FormatException('Word entry has an invalid word.');
    }
    if (category is! String ||
        category.trim().isEmpty ||
        category != category.trim()) {
      throw const FormatException('Word entry has an invalid category.');
    }
    if (difficulty != 'easy' && difficulty != 'medium') {
      throw const FormatException(
        'Word difficulty must be "easy" or "medium".',
      );
    }
    return WordEntry(
      word: word,
      category: category,
      difficulty: difficulty as String,
    );
  }

  /// Lowercase drawable word shown to players.
  final String word;

  /// Broad theme such as `animals`, `food` or `home`.
  final String category;

  /// Either `easy` or `medium`.
  final String difficulty;

  Map<String, Object?> toJson() => {
    'word': word,
    'category': category,
    'difficulty': difficulty,
  };
}

/// Validation helper for the JSON word asset.
void _validateEntries(List<WordEntry> entries) {
  if (entries.isEmpty) {
    throw const FormatException('The word list must not be empty.');
  }
  final seen = <String>{};
  for (final entry in entries) {
    final normalized = entry.word.toLowerCase();
    if (!seen.add(normalized)) {
      throw FormatException('Duplicate word in word list: "${entry.word}".');
    }
    if (entry.word.length > 30) {
      throw FormatException('Word is too long: "${entry.word}".');
    }
    if (entry.difficulty != 'easy' && entry.difficulty != 'medium') {
      throw FormatException(
        'Word difficulty must be "easy" or "medium": "${entry.word}".',
      );
    }
  }
}

/// Immutable server-side word list loaded from a JSON asset.
class WordList {
  factory WordList(Iterable<WordEntry> entries) {
    final list = List<WordEntry>.unmodifiable(entries);
    _validateEntries(list);
    return WordList._(list);
  }

  WordList._(this.entries)
    : words = List<String>.unmodifiable([
        for (final entry in entries) entry.word,
      ]);

  /// Parses and validates a JSON list of word entries.
  factory WordList.fromJsonString(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Invalid word list JSON: ${error.message}');
    }
    if (decoded is! List) {
      throw const FormatException('Word list JSON must be an array.');
    }
    return WordList([for (final item in decoded) WordEntry.fromJson(item)]);
  }

  /// Loads the default `assets/words.json` file shipped with the server.
  factory WordList.loadFromAsset([String relativePath = wordListAssetPath]) =>
      WordList.fromJsonString(loadServerAssetString(relativePath));

  static WordList? _defaultInstance;

  /// Shared lazily loaded default word list.
  static WordList get defaultInstance =>
      _defaultInstance ??= WordList.loadFromAsset();

  final List<WordEntry> entries;
  final List<String> words;

  /// Picks [count] distinct words not present in [exclude], using [random].
  ///
  /// Does not mutate [exclude]; callers that need no-repeat tracking should
  /// use [RoomWordPicker]. Throws [StateError] when fewer than [count] words
  /// remain, leaving the selection untouched.
  List<String> pickWords({
    required int count,
    required Set<String> exclude,
    required Random random,
  }) {
    if (count <= 0) {
      throw RangeError.value(count, 'count', 'Must be greater than zero.');
    }
    final available = [
      for (final word in words)
        if (!exclude.contains(word)) word,
    ];
    if (available.length < count) {
      throw StateError(
        'Only ${available.length} unused words remain; cannot pick $count.',
      );
    }
    final picked = <String>[];
    for (var i = 0; i < count; i++) {
      final index = random.nextInt(available.length);
      picked.add(available.removeAt(index));
    }
    return List<String>.unmodifiable(picked);
  }
}

/// Server-owned picker that enforces no repeated words within one room.
class RoomWordPicker {
  RoomWordPicker({WordList? wordList})
    : wordList = wordList ?? WordList.defaultInstance;

  final WordList wordList;
  final Map<String, Set<String>> _usedByRoom = {};

  /// Picks [count] distinct words that were never picked in [roomCode] and
  /// records them as used before returning.
  List<String> pick({
    required String roomCode,
    required int count,
    required Random random,
  }) {
    final used = _usedByRoom.putIfAbsent(roomCode, () => <String>{});
    final picked = wordList.pickWords(
      count: count,
      exclude: used,
      random: random,
    );
    used.addAll(picked);
    return picked;
  }

  /// Words already picked for [roomCode] in this process.
  Set<String> usedWords(String roomCode) =>
      Set<String>.unmodifiable(_usedByRoom[roomCode] ?? const <String>{});

  int usedCount(String roomCode) => _usedByRoom[roomCode]?.length ?? 0;

  /// Releases the no-repeat state when a room ends or expires.
  void forgetRoom(String roomCode) {
    _usedByRoom.remove(roomCode);
  }

  /// Clears all room state. Intended for server reset and tests.
  void reset() {
    _usedByRoom.clear();
  }
}

/// All words in the default JSON asset.
List<String> get roundWords => WordList.defaultInstance.words;
