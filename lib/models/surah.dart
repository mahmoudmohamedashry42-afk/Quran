import 'verse.dart';

/// Represents a Quranic Surah with metadata and its full list of verses.
class Surah {
  final int number;
  final String nameArabic;
  final String nameUthmani;
  final String nameEnglish;
  final String englishTranslation;
  final String revelationType; // "مكية" or "مدنية"
  final String revelationTypeEnglish; // "Meccan" or "Medinan"
  final int verseCount;
  final List<int> juzNumbers;
  final List<int> pages;
  final String? audioUrl;
  final List<Verse> verses;

  const Surah({
    required this.number,
    required this.nameArabic,
    this.nameUthmani = '',
    required this.nameEnglish,
    this.englishTranslation = '',
    required this.revelationType,
    this.revelationTypeEnglish = 'Meccan',
    required this.verseCount,
    this.juzNumbers = const [1],
    this.pages = const [1],
    this.audioUrl,
    this.verses = const [],
  });

  /// Primary starting Juz of the surah (compatible with existing UI).
  int get juzNumber => juzNumbers.isNotEmpty ? juzNumbers.first : 1;

  /// First Mushaf page where this surah starts.
  int get startPage => pages.isNotEmpty ? pages.first : 1;

  /// Last Mushaf page where this surah ends.
  int get endPage => pages.isNotEmpty ? pages.last : startPage;

  /// Al-Fatiha includes Bismillah as verse 1; At-Tawbah (9) has no Bismillah.
  bool get hasBismillahHeader => number != 1 && number != 9;

  factory Surah.fromJson(Map<String, dynamic> json) {
    final surahNumber = (json['number'] as num?)?.toInt() ?? 1;
    final rawRevelation = (json['revelationType'] as String?) ?? 'Meccan';
    final isMeccan = rawRevelation.toLowerCase() == 'meccan' ||
        rawRevelation == 'مكية';

    final rawVerses = json['ayahs'] as List<dynamic>? ??
        json['verses'] as List<dynamic>? ??
        const [];
    final parsedVerses = rawVerses
        .whereType<Map<String, dynamic>>()
        .map((v) => Verse.fromJson(v, surahNumber: surahNumber))
        .toList(growable: false);

    final parsedJuzs = _parseIntList(
      json['juzs'] ?? json['juz'],
      fallback: parsedVerses.map((v) => v.juz).toSet().toList()..sort(),
    );

    final parsedPages = _parseIntList(
      json['pages'],
      fallback: parsedVerses.map((v) => v.page).toSet().toList()..sort(),
    );

    final arabicName = (json['name'] as String?) ??
        (json['nameArabic'] as String?) ??
        '';

    return Surah(
      number: surahNumber,
      nameArabic: arabicName,
      nameUthmani: (json['nameUthmani'] as String?) ?? arabicName,
      nameEnglish: (json['englishName'] as String?) ??
          (json['nameEnglish'] as String?) ??
          '',
      englishTranslation: (json['englishNameTranslation'] as String?) ?? '',
      revelationType: isMeccan ? 'مكية' : 'مدنية',
      revelationTypeEnglish: isMeccan ? 'Meccan' : 'Medinan',
      verseCount: (json['numberOfAyahs'] as num?)?.toInt() ??
          (json['verseCount'] as num?)?.toInt() ??
          parsedVerses.length,
      juzNumbers: parsedJuzs.isNotEmpty ? parsedJuzs : const [1],
      pages: parsedPages.isNotEmpty ? parsedPages : const [1],
      audioUrl: (json['audioUrl'] as String?)?.trim(),
      verses: parsedVerses,
    );
  }

  Map<String, dynamic> toJson() => {
        'number': number,
        'name': nameArabic,
        'nameUthmani': nameUthmani,
        'englishName': nameEnglish,
        'englishNameTranslation': englishTranslation,
        'revelationType': revelationTypeEnglish,
        'numberOfAyahs': verseCount,
        'juzs': juzNumbers,
        'pages': pages,
        if (audioUrl != null && audioUrl!.isNotEmpty) 'audioUrl': audioUrl,
        'ayahs': verses.map((v) => v.toJson()).toList(growable: false),
      };

  static List<int> _parseIntList(dynamic raw, {List<int> fallback = const []}) {
    if (raw is List) {
      return raw.whereType<num>().map((e) => e.toInt()).toList(growable: false);
    }
    if (raw is num) {
      return [raw.toInt()];
    }
    return fallback;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Surah &&
          runtimeType == other.runtimeType &&
          number == other.number;

  @override
  int get hashCode => number.hashCode;
}
