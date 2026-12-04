import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';

class WordBankEntry {
  final String word;
  final String translation;
  final String langCode;
  final String context;
  final String addedAt;

  const WordBankEntry({
    required this.word,
    required this.translation,
    required this.langCode,
    this.context = '',
    required this.addedAt,
  });

  Map<String, dynamic> toJson() => {
        'word': word,
        'translation': translation,
        'langCode': langCode,
        'context': context,
        'addedAt': addedAt,
      };

  factory WordBankEntry.fromJson(Map<String, dynamic> json) => WordBankEntry(
        word: json['word'] as String,
        translation: json['translation'] as String,
        langCode: json['langCode'] as String,
        context: json['context'] as String? ?? '',
        addedAt: json['addedAt'] as String,
      );
}

class WordBankService {
  static const _boxName = 'word_bank';

  static String _key(String langCode, String word) => '$langCode|$word';

  static Future<void> addWord(WordBankEntry entry) async {
    final box = await Hive.openBox(_boxName);
    final key = _key(entry.langCode, entry.word);
    await box.put(key, jsonEncode(entry.toJson()));
  }

  static Future<List<WordBankEntry>> allWords() async {
    final box = await Hive.openBox(_boxName);
    final result = <WordBankEntry>[];
    for (final key in box.keys) {
      if (key is String) {
        final raw = box.get(key);
        if (raw is String) {
          try {
            final json = jsonDecode(raw) as Map<String, dynamic>;
            result.add(WordBankEntry.fromJson(json));
          } catch (_) {}
        }
      }
    }
    result.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    return result;
  }

  static Future<void> removeWord(String word, String langCode) async {
    final box = await Hive.openBox(_boxName);
    await box.delete(_key(langCode, word));
  }

  static Future<bool> isSaved(String word, String langCode) async {
    final box = await Hive.openBox(_boxName);
    return box.containsKey(_key(langCode, word));
  }
}
