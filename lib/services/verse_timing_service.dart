import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/surah.dart';
import '../models/verse_timing.dart';

Map<int, List<VerseTiming>> _parseVerseTimingsPayload(String jsonString) {
  final decoded = json.decode(jsonString);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Root of verse_timings.json must be an object.');
  }
  final rawSurahs = decoded['surahs'];
  if (rawSurahs is! Map<String, dynamic>) {
    throw const FormatException('Missing "surahs" map in verse_timings.json.');
  }

  final parsed = <int, List<VerseTiming>>{};
  rawSurahs.forEach((key, value) {
    final surahNumber = int.tryParse(key);
    if (surahNumber == null || value is! List) return;
    final list = value
        .whereType<Map<String, dynamic>>()
        .map(VerseTiming.fromJson)
        .toList(growable: false)
      ..sort((a, b) => a.verseNumber.compareTo(b.verseNumber));
    parsed[surahNumber] = List.unmodifiable(list);
  });
  return parsed;
}

/// Loads and queries per-verse audio timestamps (ms) for Sheikh Al-Minshawi's
/// recitation from `assets/data/verse_timings.json`, with a proportional
/// character-length fallback when timing data for a surah/verse is absent.
class VerseTimingService {
  VerseTimingService._();

  static final VerseTimingService instance = VerseTimingService._();

  static const String defaultAssetPath = 'assets/data/verse_timings.json';

  final Map<int, List<VerseTiming>> _timingsBySurah = {};
  bool _isLoaded = false;
  Future<void>? _inFlightLoad;

  bool get isLoaded => _isLoaded;

  /// Loads verse timestamps once from [assetPath]. Safe and non-blocking on failure.
  Future<void> loadTimings({
    String assetPath = defaultAssetPath,
    bool forceReload = false,
  }) async {
    if (_isLoaded && !forceReload) return;
    if (!forceReload && _inFlightLoad != null) {
      return _inFlightLoad!;
    }

    final future = _loadInternal(assetPath);
    _inFlightLoad = future;
    try {
      await future;
    } finally {
      _inFlightLoad = null;
    }
  }

  Future<void> _loadInternal(String assetPath) async {
    try {
      final jsonString = await rootBundle.loadString(assetPath);
      final parsed = _parseVerseTimingsPayload(jsonString);
      _timingsBySurah
        ..clear()
        ..addAll(parsed);
      _isLoaded = true;
    } catch (_) {
      // Fallback remains available even if asset is missing in isolated tests.
    }
  }

  /// Loads verse timestamps directly from a JSON payload string.
  void loadFromJsonString(String jsonString) {
    final parsed = _parseVerseTimingsPayload(jsonString);
    _timingsBySurah
      ..clear()
      ..addAll(parsed);
    _isLoaded = true;
  }

  @visibleForTesting
  void resetForTesting() {
    _timingsBySurah.clear();
    _isLoaded = false;
    _inFlightLoad = null;
  }

  /// Returns exact loaded timings for [surahNumber], or an empty list if none.
  List<VerseTiming> getTimingsForSurah(int surahNumber) =>
      _timingsBySurah[surahNumber] ?? const [];

  /// Returns the timing range for [verseNumber] in [surahNumber].
  /// Uses loaded JSON timestamps when available, or falls back to proportional
  /// duration estimation when [fallbackSurahDuration] and [surah] are provided.
  VerseTiming? getTimingForVerse(
    int surahNumber,
    int verseNumber, {
    Duration? fallbackSurahDuration,
    Surah? surah,
  }) {
    final exactList = _timingsBySurah[surahNumber];
    if (exactList != null && exactList.isNotEmpty) {
      final match = _binarySearchByVerseNumber(exactList, verseNumber);
      if (match != null) return match;
    }

    if (fallbackSurahDuration == null ||
        fallbackSurahDuration <= Duration.zero ||
        surah == null) {
      return null;
    }
    return _estimateVerseTiming(
      surah: surah,
      verseNumber: verseNumber,
      totalDurationMs: fallbackSurahDuration.inMilliseconds,
    );
  }

  /// Resolves which verse is currently being recited at [position] inside
  /// [surahNumber], returning `null` before verse 1 starts or after the last
  /// verse ends.
  int? getActiveVerseAtPosition(
    int surahNumber,
    Duration position, {
    Duration? fallbackSurahDuration,
    Surah? surah,
  }) {
    final posMs = position.inMilliseconds;
    if (posMs < 0) return null;

    final exactList = _timingsBySurah[surahNumber];
    if (exactList != null && exactList.isNotEmpty) {
      if (posMs < exactList.first.startMs) return null;
      if (posMs >= exactList.last.endMs) return null;

      var low = 0;
      var high = exactList.length - 1;
      while (low <= high) {
        final mid = (low + high) >> 1;
        final item = exactList[mid];
        if (posMs < item.startMs) {
          high = mid - 1;
        } else if (posMs >= item.endMs) {
          low = mid + 1;
        } else {
          return item.verseNumber;
        }
      }
      return null;
    }

    if (fallbackSurahDuration == null ||
        fallbackSurahDuration <= Duration.zero ||
        surah == null ||
        surah.verses.isEmpty) {
      return null;
    }

    final totalMs = fallbackSurahDuration.inMilliseconds;
    if (posMs >= totalMs) return null;

    var totalChars = 0;
    for (final v in surah.verses) {
      totalChars += v.textPlain.length.clamp(1, 10000);
    }
    if (totalChars <= 0) return null;

    var cumulativeChars = 0;
    for (final v in surah.verses) {
      cumulativeChars += v.textPlain.length.clamp(1, 10000);
      final endMs = ((cumulativeChars / totalChars) * totalMs).round();
      if (posMs < endMs) {
        return v.numberInSurah;
      }
    }
    return surah.verses.last.numberInSurah;
  }

  VerseTiming? _binarySearchByVerseNumber(
    List<VerseTiming> list,
    int verseNumber,
  ) {
    var low = 0;
    var high = list.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final item = list[mid];
      if (item.verseNumber == verseNumber) {
        return item;
      } else if (item.verseNumber < verseNumber) {
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return null;
  }

  VerseTiming? _estimateVerseTiming({
    required Surah surah,
    required int verseNumber,
    required int totalDurationMs,
  }) {
    if (verseNumber < 1 || totalDurationMs <= 0) return null;
    final verses = surah.verses;
    if (verses.isEmpty) {
      final count = surah.verseCount > 0 ? surah.verseCount : 1;
      final clamped = verseNumber.clamp(1, count);
      final startMs = (((clamped - 1) / count) * totalDurationMs).round();
      final endMs = ((clamped / count) * totalDurationMs).round();
      return VerseTiming(verseNumber: clamped, startMs: startMs, endMs: endMs);
    }

    var charsBefore = 0;
    var targetChars = 0;
    var totalChars = 0;
    for (final v in verses) {
      final len = v.textPlain.length.clamp(1, 10000);
      totalChars += len;
      if (v.numberInSurah < verseNumber) {
        charsBefore += len;
      } else if (v.numberInSurah == verseNumber) {
        targetChars = len;
      }
    }

    if (totalChars <= 0 || targetChars <= 0) return null;
    final startMs = ((charsBefore / totalChars) * totalDurationMs).round();
    final endMs =
        (((charsBefore + targetChars) / totalChars) * totalDurationMs).round();
    return VerseTiming(
      verseNumber: verseNumber,
      startMs: startMs,
      endMs: endMs,
    );
  }
}
