import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart';
import 'package:togetherdraw_server/src/round/quickdraw_classifier.dart';
import 'package:togetherdraw_server/src/round/word_list.dart';

import '../support/test_support.dart';

const List<String> _requiredFirstTen = [
  'apple',
  'banana',
  'house',
  'tree',
  'sun',
  'moon',
  'star',
  'cat',
  'dog',
  'fish',
];

/// Categories left out of the family-friendly word asset.
const Set<String> _excludedCategories = {
  'aircraft carrier',
  'axe',
  'rifle',
  'cannon',
  'sword',
  'syringe',
  'skull',
  'jail',
  'wine bottle',
  'wine glass',
  'underwear',
  'lighter',
  'matches',
  'angel',
  'church',
  'the eiffel tower',
  'the great wall of china',
  'the mona lisa',
  'animal migration',
  'camouflage',
  'spreadsheet',
  'passport',
  'line',
  'zigzag',
  'squiggle',
  'goatee',
  'stitches',
  'marker',
  'ceiling fan',
  'submarine',
  'scorpion',
  'mosquito',
  'sea turtle',
  'octagon',
  'hexagon',
  'cooler',
  'diving board',
  'garden hose',
  'remote control',
  'power outlet',
  'stethoscope',
  'moustache',
  'lipstick',
  'purse',
  'paint can',
};

void main() {
  group('JSON word list asset', () {
    final wordList = WordList.loadFromAsset();

    test('ships 300 unique family-friendly words with metadata', () {
      expect(wordList.entries, hasLength(300));
      expect(wordList.words, hasLength(300));
      expect(wordList.words.toSet(), hasLength(300));

      for (final entry in wordList.entries) {
        expect(entry.word, entry.word.toLowerCase());
        expect(entry.word, entry.word.trim());
        expect(entry.word, isNot(contains('  ')));
        expect(entry.word.length, inInclusiveRange(2, 30));
        expect(entry.category, isNotEmpty);
        expect(entry.category, entry.category.trim());
        expect(entry.difficulty, anyOf('easy', 'medium'));
        expect(entry.toJson(), {
          'word': entry.word,
          'category': entry.category,
          'difficulty': entry.difficulty,
        });
      }
    });

    test(
      'keeps the scripted opening words and ice cream for existing modes',
      () {
        expect(wordList.words.take(10).toList(), _requiredFirstTen);
        expect(wordList.words.indexOf('ice cream'), greaterThanOrEqualTo(0));
        // Enough distinct words for 4 players x 3 cycles x 3 offers = 108.
        expect(wordList.words.length, greaterThanOrEqualTo(108));
      },
    );

    test(
      'omits excluded sensitive, violent, adult and abstract categories',
      () {
        final words = wordList.words.toSet();
        for (final excluded in _excludedCategories) {
          expect(
            words.contains(excluded),
            isFalse,
            reason: 'excluded category "$excluded" should not be a word',
          );
        }
      },
    );

    test('every word has a trained on-device classifier label', () {
      // The classifier model is trained on Quick, Draw! categories, so the
      // game must never offer a word the local scorer cannot judge.
      final model = QuickDrawModel.defaultInstance;
      expect(model.labels, hasLength(300));
      for (final word in wordList.words) {
        expect(
          model.indexOfLabel(word),
          isNotNull,
          reason: 'missing classifier label for "$word"',
        );
      }
    });

    test('roundWords exposes the same asset-backed list', () {
      expect(roundWords, wordList.words);
      expect(roundWords[5], 'moon');
    });

    test('rejects malformed entries and JSON', () {
      expect(() => WordList.fromJsonString('not json'), throwsFormatException);
      expect(() => WordList.fromJsonString('{}'), throwsFormatException);
      expect(() => WordList.fromJsonString('[]'), throwsFormatException);
      expect(
        () => WordList.fromJsonString(
          jsonEncode([
            {'word': 'apple', 'category': 'food', 'difficulty': 'easy'},
            {'word': 'apple', 'category': 'food', 'difficulty': 'easy'},
          ]),
        ),
        throwsFormatException,
      );
      expect(
        () => WordList.fromJsonString(
          jsonEncode([
            {'word': 'apple', 'category': 'food', 'difficulty': 'hard'},
          ]),
        ),
        throwsFormatException,
      );
      expect(
        () => WordList.fromJsonString(
          jsonEncode([
            {'word': ' apple', 'category': 'food', 'difficulty': 'easy'},
          ]),
        ),
        throwsFormatException,
      );
      expect(
        () => WordList.fromJsonString(
          jsonEncode([
            {'word': 'ice  cream', 'category': 'food', 'difficulty': 'easy'},
          ]),
        ),
        throwsFormatException,
      );
      expect(
        () => WordList.fromJsonString(
          jsonEncode([
            {'word': 'apple', 'category': 'food', 'difficulty': 'easy'},
            {'word': 'Apple', 'category': 'food', 'difficulty': 'easy'},
          ]),
        ),
        throwsFormatException,
      );
      expect(
        () => WordList.fromJsonString(
          jsonEncode([
            ['apple', 'food', 'easy'],
          ]),
        ),
        throwsFormatException,
      );
    });
  });

  group('RoomWordPicker per-room no-repeat', () {
    test('never repeats a word within a room and isolates rooms', () {
      final picker = RoomWordPicker(wordList: WordList.loadFromAsset());
      final random = Random(7);
      final roomA = <String>{};
      final roomB = <String>{};

      for (var turn = 0; turn < 20; turn++) {
        final a = picker.pick(roomCode: '100001', count: 3, random: random);
        final b = picker.pick(roomCode: '200002', count: 3, random: random);
        expect(a, hasLength(3));
        expect(b, hasLength(3));
        expect(a.toSet(), hasLength(3));
        expect(b.toSet(), hasLength(3));
        for (final word in a) {
          expect(roomA.add(word), isTrue, reason: 'repeat in room A: $word');
        }
        for (final word in b) {
          expect(roomB.add(word), isTrue, reason: 'repeat in room B: $word');
        }
      }
      expect(picker.usedCount('100001'), 60);
      expect(picker.usedCount('200002'), 60);
      expect(picker.usedWords('100001'), roomA);
      expect(picker.usedWords('200002'), roomB);
    });

    test(
      'can use all 300 words in one room, then refuses without mutating state',
      () {
        final picker = RoomWordPicker(wordList: WordList.loadFromAsset());
        final random = Random(13);
        final seen = <String>{};

        for (var turn = 0; turn < 100; turn++) {
          final picked = picker.pick(
            roomCode: '300003',
            count: 3,
            random: random,
          );
          expect(picked, hasLength(3));
          for (final word in picked) {
            expect(seen.add(word), isTrue, reason: 'repeated word $word');
          }
        }
        expect(seen, hasLength(300));
        expect(picker.usedCount('300003'), 300);
        final usedBefore = picker.usedWords('300003');

        expect(
          () => picker.pick(roomCode: '300003', count: 3, random: random),
          throwsStateError,
        );
        expect(picker.usedCount('300003'), 300);
        expect(picker.usedWords('300003'), usedBefore);
      },
    );

    test('rejects invalid counts, forgets rooms and resets all state', () {
      final picker = RoomWordPicker(wordList: WordList.loadFromAsset());
      final random = Random(1);

      expect(
        () => picker.pick(roomCode: '400004', count: 0, random: random),
        throwsRangeError,
      );
      expect(
        () => picker.pick(roomCode: '400004', count: 301, random: random),
        throwsStateError,
      );
      expect(picker.usedCount('400004'), 0);

      final first = picker.pick(roomCode: '400004', count: 3, random: random);
      expect(picker.usedCount('400004'), 3);
      picker.forgetRoom('400004');
      expect(picker.usedCount('400004'), 0);
      expect(picker.usedWords('400004'), isEmpty);

      picker.pick(roomCode: '400004', count: 3, random: random);
      expect(picker.usedCount('400004'), 3);
      picker.reset();
      expect(picker.usedCount('400004'), 0);
      expect(first, hasLength(3));
    });

    test(
      'pickWords respects exclusions and leaves state untouched on failure',
      () {
        final list = WordList([
          const WordEntry(word: 'apple', category: 'food', difficulty: 'easy'),
          const WordEntry(word: 'banana', category: 'food', difficulty: 'easy'),
          const WordEntry(
            word: 'house',
            category: 'places',
            difficulty: 'easy',
          ),
        ]);
        final picked = list.pickWords(
          count: 2,
          exclude: const {'banana'},
          random: ScriptedRandom([1, 0]),
        );
        expect(picked, ['house', 'apple']);
        expect(
          () => list.pickWords(
            count: 2,
            exclude: const {'banana', 'house'},
            random: ScriptedRandom([0]),
          ),
          throwsStateError,
        );
        expect(
          () => list.pickWords(count: 0, exclude: const {}, random: Random(1)),
          throwsRangeError,
        );
      },
    );
  });
}
