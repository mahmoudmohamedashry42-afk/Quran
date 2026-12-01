import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'verse_timing_service.dart';

/// Service responsible for fetching, caching, and applying remote content
/// updates (audio base URLs, surah audio URL overrides, verse timing maps,
/// and feature flags) without requiring app reinstallation, while ensuring
/// 100% offline functionality.
class RemoteConfigService extends ChangeNotifier {
  RemoteConfigService._();

  static final RemoteConfigService instance = RemoteConfigService._();

  /// Safe default placeholder URL pointing to a remote JSON manifest/config.
  static const String defaultRemoteConfigUrl =
      'https://raw.githubusercontent.com/quran-app/remote-config/main/quran_config.json';

  String _configUrl = defaultRemoteConfigUrl;
  String get configUrl => _configUrl;
  set configUrl(String value) {
    _configUrl = value.trim();
    notifyListeners();
  }

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  DateTime? _lastSyncTime;
  DateTime? get lastSyncTime => _lastSyncTime;

  String? _syncStatusMessage;
  String? get syncStatusMessage => _syncStatusMessage;

  String? _audioBaseUrl;
  String? get audioBaseUrl => _audioBaseUrl;

  final Map<int, String> _surahAudioUrlOverrides = {};
  Map<int, String> get surahAudioUrlOverrides =>
      Map.unmodifiable(_surahAudioUrlOverrides);

  final Map<String, dynamic> _featureFlags = {};
  Map<String, dynamic> get featureFlags => Map.unmodifiable(_featureFlags);

  /// Optional test cache directory override for unit testing.
  @visibleForTesting
  Directory? testCacheDirectory;

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );

  /// Initializes the remote config service by loading locally cached config
  /// from the application documents directory.
  Future<void> init() async {
    try {
      final file = await _getCacheFile();
      if (await file.exists()) {
        final content = await file.readAsString();
        final decoded = json.decode(content);
        if (decoded is Map<String, dynamic>) {
          _parseAndApplyConfig(decoded, isFromCache: true);
        }
      }
    } catch (e) {
      debugPrint('Error loading remote config cache: $e');
    }
  }

  Future<File> _getCacheFile() async {
    final override = testCacheDirectory;
    if (override != null) {
      if (!await override.exists()) {
        await override.create(recursive: true);
      }
      return File('${override.path}/remote_config_cache.json');
    }
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return File('${Directory.systemTemp.path}/quran_remote_config_cache.json');
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}/remote_config_cache.json');
    } catch (_) {
      return File('${Directory.systemTemp.path}/quran_remote_config_cache.json');
    }
  }

  /// Resolves the effective audio URL for a given surah number, taking remote
  /// overrides and base URLs into account.
  String? resolveSurahAudioUrl(int surahNumber, String? defaultAudioUrl) {
    if (_surahAudioUrlOverrides.containsKey(surahNumber)) {
      return _surahAudioUrlOverrides[surahNumber];
    }
    if (_audioBaseUrl != null && _audioBaseUrl!.isNotEmpty) {
      final formattedNumber = surahNumber.toString().padLeft(3, '0');
      final base = _audioBaseUrl!.endsWith('/')
          ? _audioBaseUrl!
          : '${_audioBaseUrl!}/';
      return '$base$formattedNumber.mp3';
    }
    return defaultAudioUrl;
  }

  /// Manually syncs content and configuration from [configUrl].
  /// Returns `true` if sync succeeded, `false` otherwise.
  Future<bool> syncContent({String? overrideUrl}) async {
    if (_isSyncing) return false;
    _isSyncing = true;
    _syncStatusMessage = 'جاري التحقق من التحديثات...';
    notifyListeners();

    final targetUrl = (overrideUrl != null && overrideUrl.trim().isNotEmpty)
        ? overrideUrl.trim()
        : _configUrl;

    try {
      final response = await _dio.get(targetUrl);
      if (response.statusCode == 200) {
        final data = response.data;
        Map<String, dynamic> jsonMap;
        if (data is String) {
          jsonMap = json.decode(data) as Map<String, dynamic>;
        } else if (data is Map<String, dynamic>) {
          jsonMap = data;
        } else {
          throw const FormatException('بيانات التحديث غير صالحة (تنسيق غير مدعوم).');
        }

        // Save to local cache file
        final file = await _getCacheFile();
        await file.writeAsString(json.encode(jsonMap));

        _parseAndApplyConfig(jsonMap, isFromCache: false);
        _lastSyncTime = DateTime.now();
        _isSyncing = false;
        _syncStatusMessage = 'تم تحديث المحتوى بنجاح';
        notifyListeners();
        return true;
      } else {
        throw HttpException('خادم التحديث أرجع رمز خطأ: ${response.statusCode}');
      }
    } on DioException catch (e) {
      _isSyncing = false;
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError ||
          e.error is SocketException) {
        _syncStatusMessage = 'لا يوجد اتصال بالإنترنت. تم تحميل المحتوى المخزن محلياً.';
      } else {
        _syncStatusMessage = 'تعذر الاتصال بخادم التحديث: ${e.message ?? 'خطأ غير معروف'}';
      }
      notifyListeners();
      return false;
    } catch (e) {
      _isSyncing = false;
      _syncStatusMessage = 'حدث خطأ أثناء تحديث المحتوى: $e';
      notifyListeners();
      return false;
    }
  }

  void _parseAndApplyConfig(
    Map<String, dynamic> jsonMap, {
    required bool isFromCache,
  }) {
    if (jsonMap.containsKey('audioBaseUrl')) {
      _audioBaseUrl = jsonMap['audioBaseUrl'] as String?;
    }

    if (jsonMap.containsKey('surahAudioUrls') &&
        jsonMap['surahAudioUrls'] is Map) {
      final map = jsonMap['surahAudioUrls'] as Map;
      map.forEach((key, value) {
        final surahNum = int.tryParse(key.toString());
        if (surahNum != null && value is String) {
          _surahAudioUrlOverrides[surahNum] = value.trim();
        }
      });
    }

    if (jsonMap.containsKey('featureFlags') &&
        jsonMap['featureFlags'] is Map) {
      final flags = jsonMap['featureFlags'] as Map;
      flags.forEach((key, value) {
        _featureFlags[key.toString()] = value;
      });
    }

    if (jsonMap.containsKey('verseTimings') &&
        jsonMap['verseTimings'] is Map) {
      try {
        final timingsMap = jsonMap['verseTimings'];
        final wrapped = {'surahs': timingsMap};
        VerseTimingService.instance.loadFromJsonString(json.encode(wrapped));
      } catch (e) {
        debugPrint('Error applying remote verse timings override: $e');
      }
    }

    if (!isFromCache) {
      _lastSyncTime = DateTime.now();
    }
  }
}
