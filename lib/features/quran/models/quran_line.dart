class QuranWord {
  final String text;
  final int? ayahNumber;
  final int? surahNumber;
  final bool isEnd;

  const QuranWord({
    required this.text,
    this.ayahNumber,
    this.surahNumber,
    this.isEnd = false,
  });

  factory QuranWord.fromJson(Map<String, dynamic> json) {
    return QuranWord(
      text: json['text'] as String? ?? json['word'] as String? ?? '',
      ayahNumber: (json['ayah'] as num?)?.toInt() ??
          (json['verseNumber'] as num?)?.toInt(),
      surahNumber: (json['surah'] as num?)?.toInt() ??
          (json['surahNumber'] as num?)?.toInt(),
      isEnd: json['isEnd'] == true || json['ayahEnd'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'text': text,
        if (ayahNumber != null) 'ayah': ayahNumber,
        if (surahNumber != null) 'surah': surahNumber,
        if (isEnd) 'isEnd': isEnd,
      };
}

class QuranLine {
  final int lineNumber;
  final String lineType; // 'surah-header', 'basmala', 'text'
  final int? surahNumber;
  final List<QuranWord> words;

  const QuranLine({
    required this.lineNumber,
    required this.lineType,
    this.surahNumber,
    this.words = const [],
  });

  factory QuranLine.fromJson(Map<String, dynamic> json) {
    final rawWords = json['words'] as List<dynamic>? ??
        json['tokens'] as List<dynamic>? ??
        const [];
    final parsedWords = rawWords
        .whereType<Map<String, dynamic>>()
        .map(QuranWord.fromJson)
        .toList(growable: false);

    return QuranLine(
      lineNumber: (json['line_number'] as num?)?.toInt() ??
          (json['lineNumber'] as num?)?.toInt() ??
          1,
      lineType: (json['line_type'] as String?) ??
          (json['lineType'] as String?) ??
          'text',
      surahNumber: (json['surah_number'] as num?)?.toInt() ??
          (json['surahNumber'] as num?)?.toInt(),
      words: parsedWords,
    );
  }

  Map<String, dynamic> toJson() => {
        'line_number': lineNumber,
        'line_type': lineType,
        if (surahNumber != null) 'surah_number': surahNumber,
        'words': words.map((w) => w.toJson()).toList(growable: false),
      };
}
