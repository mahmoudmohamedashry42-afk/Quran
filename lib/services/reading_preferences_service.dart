import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/quran_models.dart';
import 'sqlite_quran_service.dart';

/// Offline persistence service backed by [SharedPreferences] for:
/// - Last read position (surah, verse, Mushaf page)
/// - Surah and verse bookmarks
/// - Reading appearance settings (font size, theme mode, Uthmanic script)
/// - Audio playback settings (speed, repeat mode)
class ReadingPreferencesService extends ChangeNotifier {
  ReadingPreferencesService._();

  static final ReadingPreferencesService instance =
      ReadingPreferencesService._();

  static const String _lastReadKey = 'quran_last_read_position_v1';
  static const String _bookmarksKey = 'quran_bookmarks_v1';
  static const String _fontSizeKey = 'quran_font_size_v1';
  static const String _themeModeKey = 'quran_theme_mode_v1';
  static const String _useUthmanicKey = 'quran_use_uthmanic_v1';
  static const String _audioSpeedKey = 'quran_audio_speed_v1';
  static const String _repeatModeKey = 'quran_repeat_mode_v1';

  SharedPreferences? _prefs;
  ReadingPosition _lastReadPosition = ReadingPosition.initial();
  List<QuranBookmark> _bookmarks = const [];
  final Set<String> _bookmarkIds = <String>{};
  double _fontSize = 22.0;
  String _themeMode = 'system';
  bool _useUthmanicScript = true;
  double _audioSpeed = 1.0;
  RepeatModeOption _repeatMode = RepeatModeOption.off;
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;
  ReadingPosition get lastReadPosition => _lastReadPosition;
  List<QuranBookmark> get bookmarks => _bookmarks;
  double get fontSize => _fontSize;
  String get themeMode => _themeMode;
  bool get useUthmanicScript => _useUthmanicScript;
  double get audioSpeed => _audioSpeed;
  RepeatModeOption get repeatMode => _repeatMode;

  /// Loads persisted reading state into memory. Safe to call multiple times.
  Future<void> init({bool forceReload = false}) async {
    if (_isInitialized && !forceReload) return;
    _prefs = await SharedPreferences.getInstance();
    _loadFromPrefs();
    _isInitialized = true;
    notifyListeners();
  }

  void _loadFromPrefs() {
    final prefs = _prefs;
    if (prefs == null) return;

    // Last read position
    final rawPosition = prefs.getString(_lastReadKey);
    if (rawPosition != null && rawPosition.isNotEmpty) {
      try {
        final decoded = json.decode(rawPosition);
        if (decoded is Map<String, dynamic>) {
          _lastReadPosition = ReadingPosition.fromJson(decoded);
        }
      } catch (_) {
        _lastReadPosition = ReadingPosition.initial();
      }
    } else {
      _lastReadPosition = ReadingPosition.initial();
    }

    // Bookmarks
    final rawBookmarks = prefs.getString(_bookmarksKey);
    if (rawBookmarks != null && rawBookmarks.isNotEmpty) {
      try {
        final decoded = json.decode(rawBookmarks);
        if (decoded is List) {
          final loaded = decoded
              .whereType<Map<String, dynamic>>()
              .map(QuranBookmark.fromJson)
              .toList(growable: false);
          _bookmarks = List.unmodifiable(loaded);
          _bookmarkIds
            ..clear()
            ..addAll(_bookmarks.map((b) => b.id));
        }
      } catch (_) {
        _bookmarks = const [];
        _bookmarkIds.clear();
      }
    } else {
      _bookmarks = const [];
      _bookmarkIds.clear();
    }

    // Appearance & Audio settings
    _fontSize = (prefs.getDouble(_fontSizeKey) ?? 22.0).clamp(16.0, 36.0);
    _themeMode = prefs.getString(_themeModeKey) ?? 'system';
    _useUthmanicScript = prefs.getBool(_useUthmanicKey) ?? true;
    _audioSpeed = (prefs.getDouble(_audioSpeedKey) ?? 1.0).clamp(0.5, 2.5);
    final repeatIndex = prefs.getInt(_repeatModeKey) ?? 0;
    _repeatMode = (repeatIndex >= 0 && repeatIndex < RepeatModeOption.values.length)
        ? RepeatModeOption.values[repeatIndex]
        : RepeatModeOption.off;
  }

  Future<SharedPreferences> _ensurePrefs() async {
    if (_prefs != null) return _prefs!;
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    return prefs;
  }

  /// Saves the user's latest reading position offline.
  Future<void> saveLastReadPosition({
    required int surahNumber,
    required int verseNumber,
    required int pageNumber,
  }) async {
    final next = ReadingPosition(
      surahNumber: surahNumber.clamp(1, 114),
      verseNumber: verseNumber < 1 ? 1 : verseNumber,
      pageNumber: pageNumber.clamp(1, 604),
      updatedAt: DateTime.now(),
    );
    _lastReadPosition = next;
    notifyListeners();

    try {
      await SqliteQuranService.instance.saveLastRead(next);
    } catch (_) {}

    final prefs = await _ensurePrefs();
    await prefs.setString(_lastReadKey, json.encode(next.toJson()));
  }

  bool isSurahBookmarked(int surahNumber) =>
      _bookmarkIds.contains(QuranBookmark.buildSurahId(surahNumber));

  bool isVerseBookmarked(int surahNumber, int verseNumber) =>
      _bookmarkIds.contains(QuranBookmark.buildVerseId(surahNumber, verseNumber));

  /// Toggles a bookmark on [surah] and returns `true` if now bookmarked.
  Future<bool> toggleSurahBookmark(Surah surah) async {
    final id = QuranBookmark.buildSurahId(surah.number);
    if (_bookmarkIds.contains(id)) {
      await removeBookmark(id);
      return false;
    }

    final bookmark = QuranBookmark(
      id: id,
      surahNumber: surah.number,
      pageNumber: surah.startPage,
      surahNameArabic: surah.nameArabic,
      createdAt: DateTime.now(),
    );
    await _addBookmark(bookmark);
    return true;
  }

  /// Toggles a bookmark on a specific [verse] inside [surah] and returns `true`
  /// if now bookmarked.
  Future<bool> toggleVerseBookmark(Surah surah, Verse verse) async {
    final id = QuranBookmark.buildVerseId(surah.number, verse.numberInSurah);
    if (_bookmarkIds.contains(id)) {
      await removeBookmark(id);
      return false;
    }

    final snippet = verse.textPlain.length > 72
        ? '${verse.textPlain.substring(0, 72)}...'
        : verse.textPlain;

    final bookmark = QuranBookmark(
      id: id,
      surahNumber: surah.number,
      verseNumber: verse.numberInSurah,
      pageNumber: verse.page,
      surahNameArabic: surah.nameArabic,
      verseSnippet: snippet,
      createdAt: DateTime.now(),
    );
    await _addBookmark(bookmark);
    return true;
  }

  Future<void> _addBookmark(QuranBookmark bookmark) async {
    final updated = [
      bookmark,
      ..._bookmarks.where((existing) => existing.id != bookmark.id),
    ];
    try {
      await SqliteQuranService.instance.saveBookmark(bookmark);
    } catch (_) {}
    await _persistBookmarks(updated);
  }

  /// Removes a bookmark by its [id].
  Future<void> removeBookmark(String id) async {
    if (!_bookmarkIds.contains(id)) return;
    final updated =
        _bookmarks.where((b) => b.id != id).toList(growable: false);
    try {
      await SqliteQuranService.instance.removeBookmark(id);
    } catch (_) {}
    await _persistBookmarks(updated);
  }

  Future<void> _persistBookmarks(List<QuranBookmark> updated) async {
    _bookmarks = List.unmodifiable(updated);
    _bookmarkIds
      ..clear()
      ..addAll(_bookmarks.map((b) => b.id));
    notifyListeners();

    final prefs = await _ensurePrefs();
    final encoded = json.encode(
      _bookmarks.map((b) => b.toJson()).toList(growable: false),
    );
    await prefs.setString(_bookmarksKey, encoded);
  }

  Future<void> setFontSize(double size) async {
    _fontSize = size.clamp(16.0, 36.0);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setDouble(_fontSizeKey, _fontSize);
  }

  Future<void> setThemeMode(String mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString(_themeModeKey, mode);
  }

  Future<void> setUseUthmanicScript(bool value) async {
    _useUthmanicScript = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool(_useUthmanicKey, value);
  }

  Future<void> setAudioSpeed(double speed) async {
    _audioSpeed = speed.clamp(0.5, 2.5);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setDouble(_audioSpeedKey, _audioSpeed);
  }

  Future<void> setRepeatMode(RepeatModeOption mode) async {
    _repeatMode = mode;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setInt(_repeatModeKey, mode.index);
  }

  /// Resets in-memory state for unit tests.
  @visibleForTesting
  void resetForTesting() {
    _prefs = null;
    _lastReadPosition = ReadingPosition.initial();
    _bookmarks = const [];
    _bookmarkIds.clear();
    _fontSize = 22.0;
    _themeMode = 'system';
    _useUthmanicScript = true;
    _audioSpeed = 1.0;
    _repeatMode = RepeatModeOption.off;
    _isInitialized = false;
  }
}
