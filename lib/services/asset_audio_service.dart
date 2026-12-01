import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Discovers and maps bundled surah audio files placed under `assets/audio/`
/// (such as `001.mp3`..`114.mp3` or `001-سورة_الفاتحة_...mp3`) via Flutter's
/// [AssetManifest] so they can be played offline with `AudioSource.asset(...)`.
class AssetAudioService extends ChangeNotifier {
  AssetAudioService._();

  static final AssetAudioService instance = AssetAudioService._();

  static const String audioAssetPrefix = 'assets/audio/';
  static const Set<String> _supportedExtensions = {
    '.mp3',
    '.m4a',
    '.aac',
    '.ogg',
    '.opus',
    '.wav',
  };

  final Map<int, String> _assetPathBySurah = {};
  bool _isInitialized = false;
  Future<void>? _inFlightInit;

  bool get isInitialized => _isInitialized;

  /// Surah numbers (1..114) currently mapped from `assets/audio/`.
  Set<int> get bundledSurahNumbers =>
      Set.unmodifiable(_assetPathBySurah.keys.toSet());

  /// Returns whether [surahNumber] has a bundled audio asset in `assets/audio/`.
  bool hasAssetForSurah(int surahNumber) =>
      _assetPathBySurah.containsKey(surahNumber);

  /// Returns the bundled asset path for [surahNumber] (e.g. `assets/audio/001.mp3`),
  /// or `null` if no matching file was bundled for that surah.
  String? getAssetPathForSurah(int surahNumber) =>
      _assetPathBySurah[surahNumber];

  /// Reads Flutter's [AssetManifest] and indexes all audio files under `assets/audio/`.
  Future<void> init({bool forceReload = false}) async {
    if (_isInitialized && !forceReload) return;
    if (!forceReload && _inFlightInit != null) {
      return _inFlightInit!;
    }

    final future = _initInternal();
    _inFlightInit = future;
    try {
      await future;
    } finally {
      _inFlightInit = null;
    }
  }

  Future<void> _initInternal() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _indexAssetPaths(manifest.listAssets());
      _isInitialized = true;
      notifyListeners();
    } catch (_) {
      // Safe fallback when AssetManifest is unavailable in isolated tests.
      _isInitialized = true;
    }
  }

  void _indexAssetPaths(Iterable<String> assetPaths) {
    _assetPathBySurah.clear();
    final sorted = assetPaths.toList()..sort();
    for (final assetPath in sorted) {
      if (!assetPath.startsWith(audioAssetPrefix)) continue;
      final fileName = p.basename(assetPath);
      final surahNumber = extractSurahNumberFromAssetName(fileName);
      if (surahNumber != null) {
        _assetPathBySurah.putIfAbsent(surahNumber, () => assetPath);
      }
    }
  }

  /// Extracts a surah index (1..114) from bundled audio filenames such as:
  /// `001.mp3`, `001-سورة_الفاتحة_...mp3`, `1.mp3`, or `114.m4a`.
  static int? extractSurahNumberFromAssetName(String fileName) {
    final ext = p.extension(fileName).toLowerCase();
    if (!_supportedExtensions.contains(ext)) return null;

    final match = RegExp(r'^(\d{1,3})(?:[-_. ]|$)').firstMatch(fileName);
    if (match == null) return null;

    final number = int.tryParse(match.group(1)!);
    if (number == null || number < 1 || number > 114) return null;
    return number;
  }

  @visibleForTesting
  void loadAssetPathsForTesting(Iterable<String> assetPaths) {
    _indexAssetPaths(assetPaths);
    _isInitialized = true;
    notifyListeners();
  }

  @visibleForTesting
  void resetForTesting() {
    _assetPathBySurah.clear();
    _isInitialized = false;
    _inFlightInit = null;
  }
}
