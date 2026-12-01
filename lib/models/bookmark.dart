/// Represents a locally persisted bookmark for either a Surah or a specific Verse.
class QuranBookmark {
  final String id;
  final int surahNumber;
  final int? verseNumber;
  final int pageNumber;
  final String surahNameArabic;
  final String? verseSnippet;
  final DateTime createdAt;

  const QuranBookmark({
    required this.id,
    required this.surahNumber,
    this.verseNumber,
    required this.pageNumber,
    required this.surahNameArabic,
    this.verseSnippet,
    required this.createdAt,
  });

  bool get isVerseBookmark => verseNumber != null;

  static String buildSurahId(int surahNumber) => 'surah_$surahNumber';

  static String buildVerseId(int surahNumber, int verseNumber) =>
      'verse_${surahNumber}_$verseNumber';

  factory QuranBookmark.fromJson(Map<String, dynamic> json) {
    final surah = (json['surahNumber'] as num?)?.toInt() ?? 1;
    final verse = (json['verseNumber'] as num?)?.toInt();
    final page = (json['pageNumber'] as num?)?.toInt() ?? 1;
    final millis = (json['createdAtMillis'] as num?)?.toInt() ?? 0;
    final fallbackId = verse != null
        ? buildVerseId(surah, verse)
        : buildSurahId(surah);

    return QuranBookmark(
      id: (json['id'] as String?) ?? fallbackId,
      surahNumber: surah.clamp(1, 114),
      verseNumber: verse,
      pageNumber: page.clamp(1, 604),
      surahNameArabic: (json['surahNameArabic'] as String?) ?? '',
      verseSnippet: json['verseSnippet'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(millis),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'surahNumber': surahNumber,
        if (verseNumber != null) 'verseNumber': verseNumber,
        'pageNumber': pageNumber,
        'surahNameArabic': surahNameArabic,
        if (verseSnippet != null) 'verseSnippet': verseSnippet,
        'createdAtMillis': createdAt.millisecondsSinceEpoch,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuranBookmark &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
