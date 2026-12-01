import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages local offline Sheikh Mohamed Siddiq Al-Minshawi recitation MP3
/// files strictly inside the app's internal documents directory
/// (`<ApplicationDocumentsDirectory>/audio/minshawi/001.mp3..114.mp3`).
///
/// Audio files are downloaded once on demand and never bundled in `assets/`.
class LocalAudioPathService extends ChangeNotifier {
  LocalAudioPathService._();

  static final LocalAudioPathService instance = LocalAudioPathService._();

  static const String _prefsDownloadedPathsKey = 'minshawi_downloaded_surahs_v1';
  static const String _audioSubfolderName = 'audio';
  static const String _reciterSubfolderName = 'minshawi';

  final Set<int> _downloadedSurahNumbers = <int>{};
  bool _indexInitialized = false;

  /// Optional override directory for unit/widget tests without platform channels.
  @visibleForTesting
  Directory? testAudioDirectory;

  /// Unmodifiable set of surah numbers (1..114) recorded/detected locally.
  Set<int> get downloadedSurahNumbers =>
      Set.unmodifiable(_downloadedSurahNumbers);

  /// Synchronously checks whether [surahNumber] is marked downloaded locally.
  bool isSurahDownloadedSync(int surahNumber) =>
      _downloadedSurahNumbers.contains(surahNumber);

  /// Initializes the in-memory downloaded surah set from [SharedPreferences]
  /// without blocking on network or heavy filesystem scans.
  Future<void> initDownloadedIndex({bool forceReload = false}) async {
    if (kIsWeb || (_indexInitialized && !forceReload)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = await _readDownloadedMap(prefs);
      _downloadedSurahNumbers
        ..clear()
        ..addAll(
          map.keys
              .map(int.tryParse)
              .whereType<int>()
              .where((n) => n >= 1 && n <= 114),
        );
      _indexInitialized = true;
      notifyListeners();
    } catch (_) {
      // Non-fatal in environments without preferences.
    }
  }

  /// Returns the app-internal directory where offline surah MP3s are stored:
  /// `<ApplicationDocumentsDirectory>/audio/minshawi`.
  Future<Directory> getDefaultAppAudioDirectory({
    bool createIfMissing = false,
  }) async {
    final override = testAudioDirectory;
    if (override != null) {
      if (createIfMissing && !await override.exists()) {
        await override.create(recursive: true);
      }
      return override;
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final audioDir = Directory(
      p.join(docsDir.path, _audioSubfolderName, _reciterSubfolderName),
    );
    if (createIfMissing && !await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }
    return audioDir;
  }

  /// Formats a surah number (1..114) as a 3-digit zero-padded prefix (`001`).
  String formatSurahPrefix(int surahNumber) {
    if (surahNumber < 1 || surahNumber > 114) {
      throw RangeError.range(surahNumber, 1, 114, 'surahNumber');
    }
    return surahNumber.toString().padLeft(3, '0');
  }

  /// Standard filename for a downloaded surah audio file (e.g. `001.mp3`).
  String expectedStandardFileName(int surahNumber) =>
      '${formatSurahPrefix(surahNumber)}.mp3';

  /// Expected destination path inside internal app storage for [surahNumber].
  Future<String> getExpectedTargetPathForSurah(int surahNumber) async {
    final fileName = expectedStandardFileName(surahNumber);
    final dir = await getDefaultAppAudioDirectory(createIfMissing: true);
    return p.join(dir.path, fileName);
  }

  /// Records a successfully downloaded surah audio path in [SharedPreferences]
  /// so future visits know it is available offline.
  Future<void> markSurahDownloaded(int surahNumber, String filePath) async {
    if (kIsWeb) return;
    formatSurahPrefix(surahNumber);
    _downloadedSurahNumbers.add(surahNumber);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = await _readDownloadedMap(prefs);
      map[surahNumber.toString()] = filePath;
      await prefs.setString(_prefsDownloadedPathsKey, json.encode(map));
    } catch (_) {
      // Non-fatal if preferences are unavailable.
    }
  }

  /// Removes a stale or deleted surah entry from the [SharedPreferences] index.
  Future<void> clearSurahDownloadedRecord(int surahNumber) async {
    if (kIsWeb) return;
    final removedInMemory = _downloadedSurahNumbers.remove(surahNumber);
    if (removedInMemory) {
      notifyListeners();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = await _readDownloadedMap(prefs);
      if (map.remove(surahNumber.toString()) != null) {
        await prefs.setString(_prefsDownloadedPathsKey, json.encode(map));
      }
    } catch (_) {
      // Ignore preference errors.
    }
  }

  Future<Map<String, String>> _readDownloadedMap(
    SharedPreferences prefs,
  ) async {
    final raw = prefs.getString(_prefsDownloadedPathsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        );
      }
    } catch (_) {
      // Ignore malformed cache.
    }
    return {};
  }

  Future<File?> _resolveRecordedDownload(int surahNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = await _readDownloadedMap(prefs);
      final recordedPath = map[surahNumber.toString()];
      if (recordedPath == null || recordedPath.isEmpty) return null;
      final file = File(recordedPath);
      if (await file.exists() && await file.length() > 0) {
        return file;
      }
      await clearSurahDownloadedRecord(surahNumber);
    } catch (_) {
      // Fall through to app audio directory check.
    }
    return null;
  }

  /// Resolves the local MP3 [File] for [surahNumber] (1..114) inside the
  /// app's internal documents directory (`001.mp3`..`114.mp3`).
  Future<File?> resolveSurahAudioFile(int surahNumber) async {
    if (kIsWeb) return null;
    final standardName = expectedStandardFileName(surahNumber);

    final recorded = await _resolveRecordedDownload(surahNumber);
    if (recorded != null) {
      if (_downloadedSurahNumbers.add(surahNumber)) {
        notifyListeners();
      }
      return recorded;
    }

    try {
      final dir = await getDefaultAppAudioDirectory(createIfMissing: false);
      if (!await dir.exists()) return null;

      final exactFile = File(p.join(dir.path, standardName));
      if (await exactFile.exists() && await exactFile.length() > 0) {
        if (_downloadedSurahNumbers.add(surahNumber)) {
          notifyListeners();
        }
        return exactFile;
      }
    } catch (_) {
      // Ignore if documents directory is unavailable in tests.
    }

    return null;
  }

  /// Returns the local file path for [surahNumber], or null if not yet downloaded.
  Future<String?> getSurahAudioPath(int surahNumber) async {
    final file = await resolveSurahAudioFile(surahNumber);
    return file?.path;
  }

  /// Returns a `file://` [Uri] ready for `just_audio`, or null if missing.
  Future<Uri?> getSurahAudioUri(int surahNumber) async {
    final path = await getSurahAudioPath(surahNumber);
    if (path == null) return null;
    return Uri.file(path);
  }

  /// Checks whether [surahNumber] has an offline MP3 file in internal storage.
  Future<bool> isSurahAudioAvailable(int surahNumber) async {
    final file = await resolveSurahAudioFile(surahNumber);
    return file != null;
  }

  /// Scans the internal app audio directory and returns all surah numbers (1..114)
  /// currently downloaded locally.
  Future<Set<int>> getAvailableSurahNumbers() async {
    if (kIsWeb) return const {};
    final available = <int>{};
    try {
      final dir = await getDefaultAppAudioDirectory(createIfMissing: false);
      if (!await dir.exists()) return const {};
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final surahNum = extractSurahNumberFromFileName(
          p.basename(entity.path),
        );
        if (surahNum != null && await entity.length() > 0) {
          available.add(surahNum);
        }
      }
    } catch (_) {
      // Ignore unavailable directory.
    }
    return available;
  }

  /// Computes total bytes occupied by downloaded `.mp3` files in internal storage.
  Future<int> getLocalAudioTotalBytes() async {
    if (kIsWeb) return 0;
    var totalBytes = 0;
    try {
      final dir = await getDefaultAppAudioDirectory(createIfMissing: false);
      if (!await dir.exists()) return 0;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        if (entity.path.toLowerCase().endsWith('.mp3')) {
          totalBytes += await entity.length();
        }
      }
    } catch (_) {
      // Ignore unavailable directory.
    }
    return totalBytes;
  }

  /// Extracts a surah number (1..114) from a standard filename like `001.mp3`.
  static int? extractSurahNumberFromFileName(String fileName) {
    final lower = fileName.toLowerCase();
    if (!lower.endsWith('.mp3')) return null;

    final match = RegExp(r'^(\d{3})(?:[-_. ]|$)').firstMatch(fileName);
    if (match == null) return null;

    final number = int.tryParse(match.group(1)!);
    if (number == null || number < 1 || number > 114) return null;
    return number;
  }

  @visibleForTesting
  void resetIndexForTesting() {
    _downloadedSurahNumbers.clear();
    _indexInitialized = false;
    testAudioDirectory = null;
  }
}
