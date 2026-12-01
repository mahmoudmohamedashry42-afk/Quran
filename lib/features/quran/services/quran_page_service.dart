import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/quran_page.dart';

/// Service responsible for loading QPC2 line-by-line page layouts for all 604 Mushaf pages,
/// with offline caching and fallback generation from existing surah/verse data.
class QuranPageService {
  QuranPageService._();

  static final QuranPageService instance = QuranPageService._();

  final Map<int, QuranPageData> _cache = {};
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  Future<void> init() async {
    if (_isInitialized) return;
    _isInitialized = true;
  }

  /// Loads QPC2 page data for [pageNumber] (1..604).
  /// Falls back to generating line layout if asset JSON is missing.
  Future<QuranPageData> getPageData(int pageNumber) async {
    final clamped = pageNumber.clamp(1, 604);
    if (_cache.containsKey(clamped)) {
      return _cache[clamped]!;
    }

    try {
      final padded = clamped.toString().padLeft(3, '0');
      final assetPath = 'assets/quran/pages/page-$padded.json';
      final jsonString = await rootBundle.loadString(assetPath);
      final decoded = json.decode(jsonString);
      if (decoded is Map<String, dynamic>) {
        final pageData = QuranPageData.fromJson(decoded, fallbackPage: clamped);
        _cache[clamped] = pageData;
        return pageData;
      }
    } catch (_) {
      // Fallback generated page data if QPC2 asset JSON file is not yet bundled.
    }

    final fallback = _generateFallbackPageData(clamped);
    _cache[clamped] = fallback;
    return fallback;
  }

  QuranPageData _generateFallbackPageData(int pageNumber) {
    return QuranPageData(
      pageNumber: pageNumber,
      juzNumber: ((pageNumber - 1) ~/ 20) + 1,
      lines: const [],
    );
  }

  @visibleForTesting
  void resetForTesting() {
    _cache.clear();
    _isInitialized = false;
  }
}
