import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/juz.dart';
import '../models/surah.dart';
import '../models/verse.dart';
import 'sqlite_quran_service.dart';

/// Top-level JSON parser suitable for running inside [compute].
List<Surah> _parseQuranSurahsPayload(String jsonString) {
  final decoded = json.decode(jsonString);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Root of quran_data.json must be a JSON object.');
  }
  final rawSurahs = decoded['surahs'];
  if (rawSurahs is! List) {
    throw const FormatException('Missing "surahs" list in quran_data.json.');
  }
  return rawSurahs
      .whereType<Map<String, dynamic>>()
      .map(Surah.fromJson)
      .toList(growable: false);
}

/// Offline service responsible for loading and querying Quran surahs,
/// verses (plain and Uthmanic scripts), Juz metadata, and Mushaf pages
/// from lightweight local JSON assets.
class QuranDataService {
  QuranDataService._();

  static final QuranDataService instance = QuranDataService._();

  static const String defaultAssetPath = 'assets/data/quran_data.json';

  static const List<Surah> _fallbackSurahs = [
    Surah(
      number: 1,
      nameArabic: 'الفاتحة',
      nameUthmani: 'سُورَةُ ٱلْفَاتِحَةِ',
      nameEnglish: 'Al-Faatiha',
      englishTranslation: 'The Opening',
      revelationType: 'مكية',
      revelationTypeEnglish: 'Meccan',
      verseCount: 7,
      juzNumbers: [1],
      pages: [1],
    ),
  ];

  List<Surah> _surahs = const [];
  List<Juz> _juzs = const [];
  final Map<int, Surah> _surahByNumber = {};
  final Map<int, List<Verse>> _versesByPage = {};
  final Map<int, List<Verse>> _versesByJuz = {};
  final List<_IndexedVerse> _searchIndex = [];
  final Map<int, String> _normalizedSurahNames = {};
  bool _isLoaded = false;
  Future<List<Surah>>? _inFlightLoad;

  /// Whether [defaultAssetPath] has been loaded into memory.
  bool get isLoaded => _isLoaded;

  /// All loaded surahs (114 once loaded; safe fallback beforehand).
  List<Surah> get surahs => _isLoaded ? _surahs : _fallbackSurahs;

  /// All 30 Juzs derived from loaded verse metadata.
  List<Juz> get juzs => _juzs;

  /// Loads Quran data from [assetPath] once and caches indexed lookups.
  Future<List<Surah>> loadQuranData({
    String assetPath = defaultAssetPath,
    bool forceReload = false,
  }) async {
    if (_isLoaded && !forceReload) {
      return _surahs;
    }
    if (!forceReload && _inFlightLoad != null) {
      return _inFlightLoad!;
    }

    final future = _loadInternal(assetPath);
    _inFlightLoad = future;
    try {
      return await future;
    } finally {
      _inFlightLoad = null;
    }
  }

  Future<List<Surah>> _loadInternal(String assetPath) async {
    try {
      await SqliteQuranService.instance.init();
      final surahsFromDb = await SqliteQuranService.instance.getSurahs();
      if (surahsFromDb.isNotEmpty) {
        loadFromSurahs(surahsFromDb);
        return _surahs;
      }
    } catch (e) {
      if (kDebugMode) {
        print('SQLite load failed, falling back to JSON asset: $e');
      }
    }

    final jsonString = await rootBundle.loadString(assetPath);
    final parsed = await compute(_parseQuranSurahsPayload, jsonString);
    loadFromSurahs(parsed);
    return _surahs;
  }

  /// Parses and indexes Quran data directly from a JSON string (useful for tests).
  void loadFromJsonString(String jsonString) {
    final parsed = _parseQuranSurahsPayload(jsonString);
    loadFromSurahs(parsed);
  }

  /// Indexes a pre-parsed list of [Surah] models.
  @visibleForTesting
  void loadFromSurahs(List<Surah> parsedSurahs) {
    _surahs = List.unmodifiable(parsedSurahs);
    _surahByNumber.clear();
    _versesByPage.clear();
    _versesByJuz.clear();
    _searchIndex.clear();
    _normalizedSurahNames.clear();

    final juzMap = <int, Juz>{};

    for (final surah in _surahs) {
      _surahByNumber[surah.number] = surah;
      _normalizedSurahNames[surah.number] =
          '${normalizeArabic(surah.nameArabic)} ${normalizeArabic(surah.nameUthmani)}';
      for (final verse in surah.verses) {
        _versesByPage.putIfAbsent(verse.page, () => []).add(verse);
        _versesByJuz.putIfAbsent(verse.juz, () => []).add(verse);
        _searchIndex.add(
          _IndexedVerse(
            verse: verse,
            normalizedPlain: normalizeArabic(verse.textPlain),
          ),
        );
        juzMap.putIfAbsent(
          verse.juz,
          () => Juz(
            number: verse.juz,
            startSurah: surah.nameArabic,
            startSurahNumber: surah.number,
            startVerse: verse.numberInSurah,
            startPage: verse.page,
          ),
        );
      }
    }

    final sortedJuzNumbers = juzMap.keys.toList()..sort();
    _juzs = List.unmodifiable(
      sortedJuzNumbers.map((n) => juzMap[n]!),
    );
    _isLoaded = _surahs.isNotEmpty;
  }

  /// Clears cached data (primarily for testing).
  @visibleForTesting
  void reset() {
    _surahs = const [];
    _juzs = const [];
    _surahByNumber.clear();
    _versesByPage.clear();
    _versesByJuz.clear();
    _searchIndex.clear();
    _normalizedSurahNames.clear();
    _isLoaded = false;
    _inFlightLoad = null;
  }

  /// Returns the [Surah] for [surahNumber] (1..114), or null if not found.
  Surah? getSurahByNumber(int surahNumber) => _surahByNumber[surahNumber];

  /// Returns all verses of [surahNumber], or an empty list if unavailable.
  List<Verse> getVersesForSurah(int surahNumber) =>
      _surahByNumber[surahNumber]?.verses ?? const [];

  /// Returns a specific [Verse] by [surahNumber] and [verseNumberInSurah].
  Verse? getVerse(int surahNumber, int verseNumberInSurah) {
    final verses = getVersesForSurah(surahNumber);
    if (verseNumberInSurah < 1 || verseNumberInSurah > verses.length) {
      return null;
    }
    final candidate = verses[verseNumberInSurah - 1];
    if (candidate.numberInSurah == verseNumberInSurah) {
      return candidate;
    }
    for (final v in verses) {
      if (v.numberInSurah == verseNumberInSurah) return v;
    }
    return null;
  }

  /// Returns all verses appearing on Mushaf [pageNumber] (1..604).
  List<Verse> getVersesByPage(int pageNumber) =>
      List.unmodifiable(_versesByPage[pageNumber] ?? const []);

  /// Returns all verses belonging to [juzNumber] (1..30).
  List<Verse> getVersesByJuz(int juzNumber) =>
      List.unmodifiable(_versesByJuz[juzNumber] ?? const []);

  /// Searches surahs by Arabic name, Uthmani name, English name, or number.
  List<Surah> searchSurahs(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return surahs;

    final normalizedQuery = normalizeArabic(trimmed).toLowerCase();
    final numericQuery = int.tryParse(trimmed);

    return surahs.where((surah) {
      if (numericQuery != null && surah.number == numericQuery) {
        return true;
      }
      final cachedName = _normalizedSurahNames[surah.number] ??
          '${normalizeArabic(surah.nameArabic)} ${normalizeArabic(surah.nameUthmani)}';
      return cachedName.contains(normalizedQuery) ||
          surah.nameEnglish.toLowerCase().contains(normalizedQuery) ||
          surah.englishTranslation.toLowerCase().contains(normalizedQuery);
    }).toList(growable: false);
  }

  /// Searches across all loaded verses using pre-normalized plain Arabic text.
  List<Verse> searchVerses(String query, {int? limit}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final normalizedQuery = normalizeArabic(trimmed);
    if (normalizedQuery.isEmpty) return const [];

    final matches = <Verse>[];
    for (final entry in _searchIndex) {
      if (entry.normalizedPlain.contains(normalizedQuery)) {
        matches.add(entry.verse);
        if (limit != null && matches.length >= limit) {
          return List.unmodifiable(matches);
        }
      }
    }
    return List.unmodifiable(matches);
  }

  /// Normalizes Arabic text by removing tashkeel/diacritics and unifying
  /// alef/taa marbuta/alef maqsura forms for reliable offline search.
  static String normalizeArabic(String input) {
    final withoutDiacritics = input.replaceAll(
      RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640\uFEFF]'),
      '',
    );
    return withoutDiacritics
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .trim();
  }
}

class _IndexedVerse {
  final Verse verse;
  final String normalizedPlain;

  const _IndexedVerse({
    required this.verse,
    required this.normalizedPlain,
  });
}
