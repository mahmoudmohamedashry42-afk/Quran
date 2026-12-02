import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/quran_models.dart';
import '../widgets/mushaf_verse_marker.dart';
import 'asset_audio_service.dart';
import 'local_audio_path_service.dart';
import 'quran_audio_handler.dart';
import 'quran_data_service.dart';
import 'reading_preferences_service.dart';
import 'verse_timing_service.dart';

/// Centralized offline-first audio playback controller powered by `just_audio`,
/// `audio_service` (background playback + persistent media notification), and
/// `dio` for Sheikh Mohamed Siddiq Al-Minshawi's recitation.
///
/// Audio resolution order:
/// 1. Bundled compressed audio under `assets/audio/` (`AudioSource.asset(...)`).
/// 2. Previously downloaded audio in `getApplicationDocumentsDirectory()`
///    (`AudioSource.file(...)`).
/// 3. Optional one-time `dio` download into internal app storage when
///    `audioUrl` is available.
class QuranAudioController extends ChangeNotifier {
  QuranAudioController._({
    AudioPlayer? player,
    Dio? dio,
    AssetAudioService? assetAudioService,
    LocalAudioPathService? audioPathService,
    QuranDataService? quranDataService,
    VerseTimingService? timingService,
    QuranAudioHandler? audioHandler,
    bool? enableAudioService,
  })  : _injectedPlayer = player,
        _injectedDio = dio,
        _assetAudioService = assetAudioService ?? AssetAudioService.instance,
        _audioPathService = audioPathService ?? LocalAudioPathService.instance,
        _quranDataService = quranDataService ?? QuranDataService.instance,
        _timingService = timingService ?? VerseTimingService.instance,
        _audioHandler = audioHandler,
        _enableAudioService = enableAudioService ??
            (!kIsWeb &&
                (Platform.isAndroid ||
                    Platform.isIOS ||
                    Platform.isMacOS ||
                    Platform.isLinux)) {
    _speed = ReadingPreferencesService.instance.audioSpeed;
    _repeatMode = ReadingPreferencesService.instance.repeatMode;
  }

  static final QuranAudioController instance = QuranAudioController._();

  @visibleForTesting
  factory QuranAudioController.forTesting({
    AudioPlayer? player,
    Dio? dio,
    AssetAudioService? assetAudioService,
    LocalAudioPathService? audioPathService,
    QuranDataService? quranDataService,
    VerseTimingService? timingService,
    QuranAudioHandler? audioHandler,
    bool enableAudioService = false,
  }) {
    return QuranAudioController._(
      player: player,
      dio: dio,
      assetAudioService: assetAudioService,
      audioPathService: audioPathService,
      quranDataService: quranDataService,
      timingService: timingService,
      audioHandler: audioHandler,
      enableAudioService: enableAudioService,
    );
  }

  static const List<double> supportedSpeeds = [1.0, 1.25, 1.5, 0.75];
  static const List<int> sleepTimerMinutePresets = [0, 15, 30, 60];
  static const String reciterNameArabic = 'الشيخ محمد صديق المنشاوي';

  /// Notifies listeners specifically when the active playing verse changes, preventing full-screen re-renders on position ticks.
  final ValueNotifier<int?> playingVerseNotifier = ValueNotifier<int?>(null);

  final AudioPlayer? _injectedPlayer;
  final Dio? _injectedDio;
  final AssetAudioService _assetAudioService;
  final LocalAudioPathService _audioPathService;
  final QuranDataService _quranDataService;
  final VerseTimingService _timingService;
  final bool _enableAudioService;

  AudioPlayer? _player;
  Dio? _dio;
  QuranAudioHandler? _audioHandler;
  bool _audioServiceInitAttempted = false;
  bool _notificationPermissionChecked = false;
  bool _notificationPermissionDenied = false;
  CancelToken? _activeDownloadToken;
  bool _audioSessionConfigured = false;
  bool _streamsBound = false;
  bool _isTransitioningSurah = false;
  bool _handlingVerseBoundary = false;
  int _loadGeneration = 0;

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<double>? _speedSub;
  Timer? _sleepTimer;

  Surah? _currentSurah;
  int? _activeVerseNumber;
  int? _playingVerseNumber;
  bool _singleVerseMode = false;
  VerseTiming? _targetVerseTiming;
  String? _currentFilePath;
  String? _currentAssetPath;
  bool _hasSource = false;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _isDownloading = false;
  double? _downloadProgress;
  int _downloadedBytes = 0;
  int _totalBytes = 0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _speed = 1.0;
  RepeatModeOption _repeatMode = RepeatModeOption.off;
  String? _errorMessage;
  int _sleepTimerMinutes = 0;
  DateTime? _sleepTimerEndsAt;

  Surah? get currentSurah => _currentSurah;
  int? get activeVerseNumber => _activeVerseNumber;

  /// Dynamically tracked verse currently being recited while [isPlaying] is true;
  /// `null` when paused, stopped, or outside verse bounds.
  int? get playingVerseNumber => _isPlaying ? _playingVerseNumber : null;

  bool get isSingleVerseMode => _singleVerseMode;
  String? get currentFilePath => _currentFilePath;
  String? get currentAssetPath => _currentAssetPath;
  bool get isPlayingFromBundledAsset => _currentAssetPath != null;
  bool get hasSource => _hasSource;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  bool get isDownloading => _isDownloading;
  double? get downloadProgress => _downloadProgress;
  int get downloadedBytes => _downloadedBytes;
  int get totalBytes => _totalBytes;
  bool get notificationPermissionDenied => _notificationPermissionDenied;
  String? get notificationPermissionNotice => _notificationPermissionDenied
      ? 'لم يتم منح إذن الإشعارات، لذا قد لا تظهر أزرار التحكم بالتلاوة في شريط الإشعارات أثناء التشغيل في الخلفية.'
      : null;

  String get downloadStatusText {
    if (!_isDownloading) return '';
    final progressVal = _downloadProgress;
    if (progressVal != null) {
      final pct = (progressVal * 100).clamp(0, 100).round();
      if (_totalBytes > 0) {
        final mbDown = (_downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
        final mbTotal = (_totalBytes / (1024 * 1024)).toStringAsFixed(1);
        return '$pct% ($mbDown / $mbTotal MB)';
      }
      return '$pct%';
    }
    if (_downloadedBytes > 0) {
      final mbDown = (_downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
      return '$mbDown MB';
    }
    return 'جاري التحميل...';
  }

  Duration get position => _position;
  Duration get duration => _duration;
  Duration get remaining =>
      _duration > _position ? _duration - _position : Duration.zero;
  double get progress {
    final totalMs = _duration.inMilliseconds;
    if (totalMs <= 0) return 0.0;
    return (_position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  double get speed => _speed;
  RepeatModeOption get repeatMode => _repeatMode;
  String? get errorMessage => _errorMessage;
  int get sleepTimerMinutes => _sleepTimerMinutes;
  bool get isSleepTimerActive => _sleepTimerMinutes > 0;

  bool get hasPreviousSurah =>
      _currentSurah != null && _currentSurah!.number > 1;
  bool get hasNextSurah =>
      _currentSurah != null && _currentSurah!.number < 114;

  String get repeatModeLabel => switch (_repeatMode) {
        RepeatModeOption.off => 'إيقاف',
        RepeatModeOption.repeatVerse => 'تكرار الآية',
        RepeatModeOption.repeatSurah => 'تكرار السورة',
      };

  String get speedLabel => '${_speed}x';

  String get sleepTimerLabel {
    if (_sleepTimerMinutes <= 0) return 'إيقاف';
    if (_sleepTimerEndsAt != null) {
      final minsLeft = _sleepTimerEndsAt!.difference(DateTime.now()).inMinutes;
      if (minsLeft > 0) return '$minsLeft د';
    }
    return '$_sleepTimerMinutes د';
  }

  QuranAudioHandler _buildHandler() {
    return QuranAudioHandler(
      onPlay: play,
      onPause: pause,
      onStop: stop,
      onSeek: seekTo,
      onSkipToNext: () async {
        await playNextSurah();
      },
      onSkipToPrevious: () async {
        await playPreviousSurah();
      },
      onFastForward: () => skipForward(),
      onRewind: () => skipBackward(),
      onSetSpeed: setSpeed,
      onSetRepeatMode: (mode) async {
        final mapped = switch (mode) {
          AudioServiceRepeatMode.one => RepeatModeOption.repeatVerse,
          AudioServiceRepeatMode.all ||
          AudioServiceRepeatMode.group =>
            RepeatModeOption.repeatSurah,
          AudioServiceRepeatMode.none => RepeatModeOption.off,
        };
        await setRepeatMode(mapped);
      },
    );
  }

  Future<void> _ensureAudioServiceInitialized() async {
    if (!_enableAudioService || _audioHandler != null || _audioServiceInitAttempted) {
      return;
    }
    _audioServiceInitAttempted = true;
    try {
      _audioHandler = await AudioService.init(
        builder: _buildHandler,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.quran.app.quran.channel.audio',
          androidNotificationChannelName: 'تلاوة القرآن الكريم',
          androidNotificationChannelDescription: reciterNameArabic,
          notificationColor: Color(0xFF1B5E20),
          androidNotificationIcon: 'mipmap/ic_launcher',
          androidNotificationClickStartsActivity: true,
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: false,
          fastForwardInterval: Duration(seconds: 10),
          rewindInterval: Duration(seconds: 10),
        ),
      );
    } on MissingPluginException {
      // Safe fallback in unit tests or desktop targets without audio_service.
    } on PlatformException {
      // Safe fallback if background service fails to bind.
    } catch (_) {
      // Non-fatal; playback still works via just_audio directly.
    }
  }

  Future<void> _ensureNotificationPermission() async {
    if (_notificationPermissionChecked || kIsWeb || !Platform.isAndroid) return;
    _notificationPermissionChecked = true;
    try {
      var status = await Permission.notification.status;
      if (status.isDenied) {
        status = await Permission.notification.request();
      }
      final denied = status.isDenied || status.isPermanentlyDenied;
      if (_notificationPermissionDenied != denied) {
        _notificationPermissionDenied = denied;
        notifyListeners();
      }
    } on MissingPluginException {
      // Safe fallback in tests.
    } catch (_) {
      // Never crash on permission check.
    }
  }

  /// Opens system app settings so the user can re-enable notification permission.
  Future<void> openNotificationSettings() async {
    try {
      await openAppSettings();
      _notificationPermissionChecked = false;
    } catch (_) {
      // Ignore on unsupported platforms.
    }
  }

  void _syncNotificationMetadata() {
    final handler = _audioHandler;
    final surah = _currentSurah;
    if (handler == null || surah == null) return;

    final versePart = _playingVerseNumber != null
        ? ' • آية ${toArabicIndicDigits(_playingVerseNumber!)}'
        : '';
    handler.updateNowPlaying(
      surahNumber: surah.number,
      title: 'سورة ${surah.nameArabic}$versePart',
      artist: reciterNameArabic,
      duration: _duration,
    );
  }

  void _broadcastPlaybackState({
    AudioProcessingState? processingState,
  }) {
    final handler = _audioHandler;
    if (handler == null) return;

    final resolvedProcessing = processingState ??
        (_isLoading
            ? AudioProcessingState.loading
            : _hasSource
                ? AudioProcessingState.ready
                : AudioProcessingState.idle);

    final mappedRepeat = switch (_repeatMode) {
      RepeatModeOption.off => AudioServiceRepeatMode.none,
      RepeatModeOption.repeatVerse => AudioServiceRepeatMode.one,
      RepeatModeOption.repeatSurah => AudioServiceRepeatMode.all,
    };

    handler.broadcastState(
      playing: _isPlaying,
      processingState: resolvedProcessing,
      position: _position,
      speed: _speed,
      repeatMode: mappedRepeat,
      canSkipPrevious: hasPreviousSurah,
      canSkipNext: hasNextSurah,
    );
  }

  AudioPlayer _ensurePlayer() {
    if (_player != null) return _player!;
    final player = _injectedPlayer ?? AudioPlayer();
    _player = player;
    _bindStreams(player);
    return player;
  }

  void _bindStreams(AudioPlayer player) {
    if (_streamsBound) return;
    _streamsBound = true;

    _playingSub = player.playingStream.listen((playing) {
      var changed = false;
      if (_isPlaying != playing) {
        _isPlaying = playing;
        changed = true;
      }
      if (!playing && _playingVerseNumber != null) {
        _playingVerseNumber = null;
        changed = true;
      } else if (playing && _currentSurah != null) {
        final resolved = _resolveActiveVerseForPosition(_position);
        if (resolved != _playingVerseNumber) {
          _playingVerseNumber = resolved;
          changed = true;
        }
      }
      if (changed) {
        _syncNotificationMetadata();
        _broadcastPlaybackState();
        notifyListeners();
      }
    });

    _positionSub = player.positionStream.listen((pos) {
      _position = pos;
      if (_isPlaying && _currentSurah != null) {
        _handlePositionProgress(pos);
      } else {
        notifyListeners();
      }
    });

    _durationSub = player.durationStream.listen((dur) {
      final resolved = dur ?? Duration.zero;
      if (_duration != resolved) {
        _duration = resolved;
        _syncNotificationMetadata();
        notifyListeners();
      }
    });

    _speedSub = player.speedStream.listen((spd) {
      if (_speed != spd) {
        _speed = spd;
        _broadcastPlaybackState();
        notifyListeners();
      }
    });

    _playerStateSub = player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _handleTrackCompleted();
      }
    });
  }

  int? _resolveActiveVerseForPosition(Duration pos) {
    final surah = _currentSurah;
    if (surah == null) return null;
    if (_singleVerseMode &&
        _targetVerseTiming != null &&
        _targetVerseTiming!.containsMs(pos.inMilliseconds)) {
      return _targetVerseTiming!.verseNumber;
    }
    return _timingService.getActiveVerseAtPosition(
      surah.number,
      pos,
      fallbackSurahDuration: _duration,
      surah: surah,
    );
  }

  void _handlePositionProgress(Duration pos) {
    final surah = _currentSurah;
    if (surah == null) {
      notifyListeners();
      return;
    }

    if (!_handlingVerseBoundary) {
      if (_singleVerseMode && _targetVerseTiming != null) {
        if (pos.inMilliseconds >= _targetVerseTiming!.endMs) {
          unawaited(_handleVerseBoundaryReached(_targetVerseTiming!));
          return;
        }
      } else if (_repeatMode == RepeatModeOption.repeatVerse) {
        final verseToRepeat = _playingVerseNumber ?? _activeVerseNumber;
        if (verseToRepeat != null) {
          final timing = _timingService.getTimingForVerse(
            surah.number,
            verseToRepeat,
            fallbackSurahDuration: _duration,
            surah: surah,
          );
          if (timing != null &&
              timing.endMs > timing.startMs &&
              pos.inMilliseconds >= timing.endMs) {
            unawaited(_handleVerseBoundaryReached(timing));
            return;
          }
        }
      }
    }

    final prevPlayingVerse = _playingVerseNumber;
    final resolvedVerse = _resolveActiveVerseForPosition(pos);
    if (resolvedVerse != null) {
      _activeVerseNumber = resolvedVerse;
    }
    _playingVerseNumber = resolvedVerse;
    if (prevPlayingVerse != _playingVerseNumber) {
      _syncNotificationMetadata();
      playingVerseNotifier.value = resolvedVerse;
      notifyListeners();
    }
  }

  Future<void> _handleVerseBoundaryReached(VerseTiming timing) async {
    if (_handlingVerseBoundary) return;
    _handlingVerseBoundary = true;
    try {
      final player = _player;
      if (player == null) return;

      if (_repeatMode == RepeatModeOption.repeatVerse) {
        await player.seek(timing.startDuration);
        _position = timing.startDuration;
        _playingVerseNumber = timing.verseNumber;
        _activeVerseNumber = timing.verseNumber;
        _syncNotificationMetadata();
        _broadcastPlaybackState();
        notifyListeners();
        return;
      }

      if (_singleVerseMode) {
        await player.pause();
        _singleVerseMode = false;
        _targetVerseTiming = null;
        _playingVerseNumber = null;
        _isPlaying = false;
        _syncNotificationMetadata();
        _broadcastPlaybackState();
        notifyListeners();
      }
    } finally {
      _handlingVerseBoundary = false;
    }
  }

  Future<void> _configureAudioSession() async {
    if (_audioSessionConfigured) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _audioSessionConfigured = true;
    } on MissingPluginException {
      // Safe fallback in unit tests or unsupported platforms.
    } catch (_) {
      // Non-fatal if audio session plugin is unavailable.
    }
  }

  Future<void> _handleTrackCompleted() async {
    if (_isTransitioningSurah) return;
    _isTransitioningSurah = true;
    try {
      if (_repeatMode == RepeatModeOption.repeatVerse &&
          _targetVerseTiming != null) {
        final player = _player;
        if (player != null) {
          await player.seek(_targetVerseTiming!.startDuration);
          await player.play();
        }
        return;
      }

      if (_repeatMode == RepeatModeOption.repeatSurah) {
        final player = _player;
        if (player != null) {
          await player.seek(Duration.zero);
          await player.play();
        }
        return;
      }

      final active = _currentSurah;
      if (!_singleVerseMode && active != null && active.number < 114) {
        final nextSurah = _quranDataService.getSurahByNumber(active.number + 1);
        if (nextSurah != null) {
          await _assetAudioService.init();
          final nextAsset = _assetAudioService.getAssetPathForSurah(
            nextSurah.number,
          );
          if (nextAsset != null) {
            _activeVerseNumber = null;
            _targetVerseTiming = null;
            await _loadResolvedSource(
              nextSurah,
              AudioSource.asset(nextAsset),
              assetPath: nextAsset,
              autoPlay: true,
            );
            return;
          }

          final nextFile =
              await _audioPathService.resolveSurahAudioFile(nextSurah.number);
          if (nextFile != null) {
            _activeVerseNumber = null;
            _targetVerseTiming = null;
            await _loadResolvedSource(
              nextSurah,
              AudioSource.file(nextFile.path),
              filePath: nextFile.path,
              autoPlay: true,
            );
            return;
          }
        }
      }

      final player = _player;
      if (player != null) {
        await player.pause();
        await player.seek(Duration.zero);
      }
      _singleVerseMode = false;
      _targetVerseTiming = null;
      _playingVerseNumber = null;
      _position = Duration.zero;
      _isPlaying = false;
      _syncNotificationMetadata();
      _broadcastPlaybackState(processingState: AudioProcessingState.completed);
      notifyListeners();
    } finally {
      _isTransitioningSurah = false;
    }
  }

  Dio _ensureDio() {
    return _dio ??= (_injectedDio ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 20),
            receiveTimeout: const Duration(minutes: 5),
            followRedirects: true,
          ),
        ));
  }

  void _cancelActiveDownloadToken() {
    final token = _activeDownloadToken;
    if (token != null && !token.isCancelled) {
      token.cancel('superseded');
    }
    _activeDownloadToken = null;
  }

  /// Loads the offline recitation MP3 for [surah] from:
  /// 1) bundled `assets/audio/` (`AudioSource.asset`),
  /// 2) internal app storage (`AudioSource.file`), or
  /// 3) one-time `dio` download if [downloadIfMissing] is `true`.
  Future<bool> loadSurah(
    Surah surah, {
    bool autoPlay = false,
    bool downloadIfMissing = true,
    bool preserveVerseSelection = false,
  }) async {
    final generation = ++_loadGeneration;
    _cancelActiveDownloadToken();
    _currentSurah = surah;
    if (!preserveVerseSelection) {
      _singleVerseMode = false;
      _targetVerseTiming = null;
      _activeVerseNumber = null;
      _playingVerseNumber = null;
    }
    _isLoading = true;
    _isDownloading = false;
    _downloadProgress = null;
    _downloadedBytes = 0;
    _totalBytes = 0;
    _errorMessage = null;
    notifyListeners();

    try {
      // 1. Check bundled compressed folder in assets/audio/
      await _assetAudioService.init();
      if (generation != _loadGeneration) return false;

      final bundledAssetPath =
          _assetAudioService.getAssetPathForSurah(surah.number);
      if (bundledAssetPath != null) {
        return await _loadResolvedSource(
          surah,
          AudioSource.asset(bundledAssetPath),
          assetPath: bundledAssetPath,
          autoPlay: autoPlay,
          generation: generation,
        );
      }

      // 2. Check internal documents storage
      final file = await _audioPathService.resolveSurahAudioFile(surah.number);
      if (generation != _loadGeneration) return false;

      if (file != null && await file.exists() && await file.length() > 0) {
        return await _loadResolvedSource(
          surah,
          AudioSource.file(file.path),
          filePath: file.path,
          autoPlay: autoPlay,
          generation: generation,
        );
      }

      // 3. Not yet present locally
      if (!downloadIfMissing) {
        if (generation != _loadGeneration) return false;
        _hasSource = false;
        _currentFilePath = null;
        _currentAssetPath = null;
        _isPlaying = false;
        _playingVerseNumber = null;
        _position = Duration.zero;
        _duration = Duration.zero;
        _errorMessage = _missingFileMessage(surah);
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final url = surah.audioUrl?.trim();
      if (url == null || url.isEmpty) {
        if (generation != _loadGeneration) return false;
        _handleAudioError(
          'رابط التلاوة غير متوفر لسورة ${surah.nameArabic}، ولم يتم العثور على ملفها في المجلد الصوتي.',
        );
        return false;
      }

      return await _downloadAndLoadSurah(
        surah,
        url: url,
        autoPlay: autoPlay,
        generation: generation,
      );
    } on FileSystemException catch (e) {
      if (generation != _loadGeneration) return false;
      _handleAudioError(
        'تعذر الوصول إلى ملف التلاوة في وحدة تخزين التطبيق. (${e.message})',
      );
      return false;
    } on PlatformException catch (e) {
      if (generation != _loadGeneration) return false;
      _handleAudioError(
        'حدث خطأ في مشغل الصوت أو التخزين: ${e.message ?? e.code}',
      );
      return false;
    } catch (e) {
      if (generation != _loadGeneration) return false;
      _handleAudioError('تعذر تشغيل التلاوة: $e');
      return false;
    }
  }

  Future<bool> _downloadAndLoadSurah(
    Surah surah, {
    required String url,
    required bool autoPlay,
    required int generation,
    bool loadAfterDownload = true,
  }) async {
    final targetPath =
        await _audioPathService.getExpectedTargetPathForSurah(surah.number);
    final partPath = '$targetPath.part';
    final partFile = File(partPath);
    final cancelToken = CancelToken();
    _activeDownloadToken = cancelToken;

    _hasSource = false;
    _currentFilePath = null;
    _currentAssetPath = null;
    _isPlaying = false;
    _playingVerseNumber = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _isLoading = true;
    _isDownloading = true;
    _downloadProgress = 0.0;
    _downloadedBytes = 0;
    _totalBytes = 0;
    notifyListeners();

    var lastReportedPct = -1;

    try {
      if (await partFile.exists()) {
        await partFile.delete();
      }

      await _ensureDio().download(
        url,
        partPath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (generation != _loadGeneration) return;
          _downloadedBytes = received;
          _totalBytes = total > 0 ? total : 0;
          if (total > 0) {
            final pct = ((received / total) * 100).floor();
            _downloadProgress = (received / total).clamp(0.0, 1.0);
            if (pct != lastReportedPct) {
              lastReportedPct = pct;
              notifyListeners();
            }
          } else {
            _downloadProgress = null;
            notifyListeners();
          }
        },
      );

      if (generation != _loadGeneration) {
        await _safeDeleteFile(partFile);
        return false;
      }

      if (!await partFile.exists() || await partFile.length() <= 0) {
        await _safeDeleteFile(partFile);
        _handleAudioError(
          'اكتمل التنزيل لكن الملف الناتج فارغ. يرجى المحاولة مرة أخرى.',
        );
        return false;
      }

      final targetFile = File(targetPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      final savedFile = await partFile.rename(targetPath);
      await _audioPathService.markSurahDownloaded(surah.number, savedFile.path);

      if (_activeDownloadToken == cancelToken) {
        _activeDownloadToken = null;
      }
      _isDownloading = false;
      _downloadProgress = 1.0;

      if (loadAfterDownload) {
        return await _loadResolvedSource(
          surah,
          AudioSource.file(savedFile.path),
          filePath: savedFile.path,
          autoPlay: autoPlay,
          generation: generation,
        );
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } on DioException catch (e) {
      await _safeDeleteFile(partFile);
      if (_activeDownloadToken == cancelToken) {
        _activeDownloadToken = null;
      }
      if (generation != _loadGeneration) return false;

      if (e.type == DioExceptionType.cancel || cancelToken.isCancelled) {
        _handleAudioError('تم إلغاء تحميل سورة ${surah.nameArabic}.');
        return false;
      }

      final isOfflineError = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.error is SocketException;

      if (isOfflineError) {
        _handleAudioError(
          'لا يوجد اتصال بالإنترنت لتحميل سورة ${surah.nameArabic} لأول مرة. بعد التحميل ستعمل السورة بدون إنترنت دائماً.',
        );
      } else if (e.type == DioExceptionType.badResponse) {
        final code = e.response?.statusCode;
        _handleAudioError(
          'تعذر تحميل تلاوة سورة ${surah.nameArabic} من الخادم${code != null ? ' (رمز $code)' : ''}. يرجى المحاولة لاحقاً.',
        );
      } else {
        _handleAudioError(
          'حدث خطأ أثناء تحميل تلاوة سورة ${surah.nameArabic}: ${e.message ?? 'يرجى المحاولة مرة أخرى'}',
        );
      }
      return false;
    } catch (e) {
      await _safeDeleteFile(partFile);
      if (_activeDownloadToken == cancelToken) {
        _activeDownloadToken = null;
      }
      if (generation != _loadGeneration) return false;
      _handleAudioError('تعذر حفظ ملف التلاوة محلياً: $e');
      return false;
    }
  }

  Future<void> _safeDeleteFile(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }

  /// Cancels any active surah audio download.
  void cancelDownload() {
    if (!_isDownloading) return;
    _activeDownloadToken?.cancel('user_cancelled');
  }

  /// Downloads [surah] once to internal app storage without interrupting any
  /// currently playing audio or initializing the native player.
  Future<bool> downloadSurahOnly(Surah surah) async {
    final generation = ++_loadGeneration;
    _cancelActiveDownloadToken();
    _currentSurah = surah;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    await _assetAudioService.init();
    if (_assetAudioService.hasAssetForSurah(surah.number)) {
      _isLoading = false;
      notifyListeners();
      return true;
    }

    final existing = await _audioPathService.resolveSurahAudioFile(surah.number);
    if (generation != _loadGeneration) return false;
    if (existing != null &&
        await existing.exists() &&
        await existing.length() > 0) {
      await _audioPathService.markSurahDownloaded(surah.number, existing.path);
      _isLoading = false;
      notifyListeners();
      return true;
    }

    final url = surah.audioUrl?.trim();
    if (url == null || url.isEmpty) {
      _isLoading = false;
      _errorMessage = 'رابط التلاوة غير متوفر لسورة ${surah.nameArabic}.';
      notifyListeners();
      return false;
    }

    return _downloadAndLoadSurah(
      surah,
      url: url,
      autoPlay: false,
      generation: generation,
      loadAfterDownload: false,
    );
  }

  /// Plays Sheikh Al-Minshawi's recitation starting at [verse] in [surah].
  Future<bool> playFromVerse(
    Surah surah,
    Verse verse, {
    bool continuous = false,
  }) async {
    await _timingService.loadTimings();

    _activeVerseNumber = verse.numberInSurah;
    _singleVerseMode = !continuous;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final needsLoad = _currentSurah?.number != surah.number || !_hasSource;
    if (needsLoad) {
      final loaded = await loadSurah(
        surah,
        autoPlay: false,
        downloadIfMissing: true,
        preserveVerseSelection: true,
      );
      if (!loaded) {
        _singleVerseMode = false;
        _targetVerseTiming = null;
        _playingVerseNumber = null;
        return false;
      }
    }

    final timing = _timingService.getTimingForVerse(
      surah.number,
      verse.numberInSurah,
      fallbackSurahDuration: _duration,
      surah: surah,
    );
    _targetVerseTiming = timing;
    _playingVerseNumber = verse.numberInSurah;
    _isLoading = false;

    final seekTarget = timing?.startDuration ?? Duration.zero;
    if (seekTarget > Duration.zero || _position > Duration.zero) {
      await seekTo(seekTarget);
    }
    await play();
    notifyListeners();
    return true;
  }

  /// Switches between stopping after the tapped verse vs continuous playback.
  void setContinuousMode(bool continuous) {
    _singleVerseMode = !continuous;
    if (continuous) {
      _targetVerseTiming = null;
    }
    notifyListeners();
  }

  /// Retries loading/downloading the current surah.
  Future<bool> retryCurrentSurah() async {
    final active = _currentSurah;
    if (active == null) return false;
    return loadSurah(active, autoPlay: true, downloadIfMissing: true);
  }

  Future<bool> _loadResolvedSource(
    Surah surah,
    AudioSource audioSource, {
    String? filePath,
    String? assetPath,
    required bool autoPlay,
    int? generation,
  }) async {
    try {
      await _ensureAudioServiceInitialized();
      await _configureAudioSession();
      if (generation != null && generation != _loadGeneration) return false;
      final player = _ensurePlayer();

      _currentSurah = surah;
      _currentFilePath = filePath;
      _currentAssetPath = assetPath;
      _errorMessage = null;
      _position = Duration.zero;

      final loadedDuration = await player.setAudioSource(audioSource);
      if (generation != null && generation != _loadGeneration) return false;
      _duration = loadedDuration ?? Duration.zero;
      _hasSource = true;

      await player.setSpeed(_speed);
      await player.setLoopMode(
        _repeatMode == RepeatModeOption.repeatSurah
            ? LoopMode.one
            : LoopMode.off,
      );

      _isLoading = false;
      _syncNotificationMetadata();
      _broadcastPlaybackState(processingState: AudioProcessingState.ready);
      notifyListeners();

      if (autoPlay && (generation == null || generation == _loadGeneration)) {
        await play();
      }
      return true;
    } on MissingPluginException {
      _handleAudioError(
        'مشغل الصوت المحلي غير مدعوم في بيئة التشغيل الحالية.',
      );
      return false;
    } on PlayerException catch (e) {
      _handleAudioError(
        'تعذر قراءة الملف الصوتي (${e.message ?? 'تنسيق غير مدعوم'}).',
      );
      return false;
    } on PlatformException catch (e) {
      _handleAudioError(
        'تعذر فتح الملف الصوتي بسبب الصلاحيات أو المسار: ${e.message ?? e.code}',
      );
      return false;
    }
  }

  String _missingFileMessage(Surah surah) {
    return 'سورة ${surah.nameArabic} غير محملة بعد في ذاكرة التطبيق. اضغط تشغيل لتحميلها مرة واحدة والاستماع إليها بدون إنترنت.';
  }

  void _handleAudioError(String message) {
    _hasSource = false;
    _isPlaying = false;
    _playingVerseNumber = null;
    _currentAssetPath = null;
    _currentFilePath = null;
    _isLoading = false;
    _isDownloading = false;
    _downloadProgress = null;
    _errorMessage = message;
    _broadcastPlaybackState(processingState: AudioProcessingState.error);
    notifyListeners();
  }

  /// Toggles play/pause, or loads [fallbackSurah] / [currentSurah] if none loaded yet.
  Future<void> togglePlayPause({Surah? fallbackSurah}) async {
    final target = _currentSurah ?? fallbackSurah;
    if (!_hasSource) {
      if (target != null) {
        await loadSurah(target, autoPlay: true, downloadIfMissing: true);
      }
      return;
    }

    if (_isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> play() async {
    if (!_hasSource) {
      if (_currentSurah != null) {
        await loadSurah(_currentSurah!, autoPlay: true);
      }
      return;
    }
    try {
      await _ensureAudioServiceInitialized();
      await _ensureNotificationPermission();
      await _ensurePlayer().play();
      _isPlaying = true;
      if (_currentSurah != null) {
        _playingVerseNumber = _resolveActiveVerseForPosition(_position);
      }
      _syncNotificationMetadata();
      _broadcastPlaybackState(processingState: AudioProcessingState.ready);
      notifyListeners();
    } catch (e) {
      _handleAudioError('تعذر بدء التشغيل: $e');
    }
  }

  Future<void> pause() async {
    _playingVerseNumber = null;
    _isPlaying = false;
    if (_player != null) {
      try {
        await _player!.pause();
      } catch (_) {
        // Ignore pause errors when player is idle.
      }
    }
    _syncNotificationMetadata();
    _broadcastPlaybackState();
    notifyListeners();
  }

  Future<void> stop() async {
    _singleVerseMode = false;
    _targetVerseTiming = null;
    _playingVerseNumber = null;
    _position = Duration.zero;
    if (_player != null) {
      try {
        await _player!.pause();
        await _player!.seek(Duration.zero);
      } catch (_) {
        // Ignore stop errors when player is idle.
      }
    }
    _isPlaying = false;
    _audioHandler?.clearNotificationState();
    notifyListeners();
  }

  Future<void> seekTo(Duration target) async {
    if (!_hasSource || _player == null) return;
    final clampedMs = target.inMilliseconds.clamp(
      0,
      _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 0,
    );
    final clamped = Duration(milliseconds: clampedMs);
    await _player!.seek(clamped);
    _position = clamped;
    final resolved = _resolveActiveVerseForPosition(clamped);
    if (resolved != null) {
      _activeVerseNumber = resolved;
    }
    if (_isPlaying) {
      _playingVerseNumber = resolved;
    }
    _syncNotificationMetadata();
    _broadcastPlaybackState();
    notifyListeners();
  }

  Future<void> seekToProgress(double value) async {
    final totalMs = _duration.inMilliseconds;
    if (totalMs <= 0) return;
    final clamped = value.clamp(0.0, 1.0);
    await seekTo(Duration(milliseconds: (totalMs * clamped).round()));
  }

  Future<void> skipForward({
    Duration offset = const Duration(seconds: 10),
  }) async {
    await seekTo(_position + offset);
  }

  Future<void> skipBackward({
    Duration offset = const Duration(seconds: 10),
  }) async {
    final next = _position - offset;
    await seekTo(next.isNegative ? Duration.zero : next);
  }

  Future<bool> playPreviousSurah() async {
    final active = _currentSurah;
    if (active == null || active.number <= 1) return false;
    final prev = _quranDataService.getSurahByNumber(active.number - 1);
    if (prev == null) return false;
    return loadSurah(prev, autoPlay: true);
  }

  Future<bool> playNextSurah() async {
    final active = _currentSurah;
    if (active == null || active.number >= 114) return false;
    final next = _quranDataService.getSurahByNumber(active.number + 1);
    if (next == null) return false;
    return loadSurah(next, autoPlay: true);
  }

  Future<void> cycleSpeed() async {
    final currentIndex = supportedSpeeds.indexOf(_speed);
    final nextIndex =
        currentIndex < 0 ? 0 : (currentIndex + 1) % supportedSpeeds.length;
    await setSpeed(supportedSpeeds[nextIndex]);
  }

  Future<void> setSpeed(double newSpeed) async {
    _speed = newSpeed;
    await ReadingPreferencesService.instance.setAudioSpeed(newSpeed);
    if (_player != null) {
      try {
        await _player!.setSpeed(newSpeed);
      } catch (_) {
        // Ignore if player not yet initialized.
      }
    }
    _broadcastPlaybackState();
    notifyListeners();
  }

  Future<void> cycleRepeatMode() async {
    final next = switch (_repeatMode) {
      RepeatModeOption.off => RepeatModeOption.repeatVerse,
      RepeatModeOption.repeatVerse => RepeatModeOption.repeatSurah,
      RepeatModeOption.repeatSurah => RepeatModeOption.off,
    };
    await setRepeatMode(next);
  }

  Future<void> setRepeatMode(RepeatModeOption mode) async {
    _repeatMode = mode;
    await ReadingPreferencesService.instance.setRepeatMode(mode);
    if (_player != null) {
      try {
        await _player!.setLoopMode(
          mode == RepeatModeOption.repeatSurah ? LoopMode.one : LoopMode.off,
        );
      } catch (_) {
        // Ignore if player not yet initialized.
      }
    }
    _broadcastPlaybackState();
    notifyListeners();
  }

  void cycleSleepTimer() {
    final idx = sleepTimerMinutePresets.indexOf(_sleepTimerMinutes);
    final nextMinutes = idx < 0
        ? sleepTimerMinutePresets[1]
        : sleepTimerMinutePresets[(idx + 1) % sleepTimerMinutePresets.length];
    setSleepTimer(nextMinutes);
  }

  void setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerMinutes = minutes;

    if (minutes <= 0) {
      _sleepTimerEndsAt = null;
      notifyListeners();
      return;
    }

    _sleepTimerEndsAt = DateTime.now().add(Duration(minutes: minutes));
    _sleepTimer = Timer(Duration(minutes: minutes), () {
      _sleepTimerMinutes = 0;
      _sleepTimerEndsAt = null;
      pause();
      notifyListeners();
    });
    notifyListeners();
  }

  /// Formats a [Duration] as `MM:SS` or `HH:MM:SS` when >= 1 hour.
  static String formatDuration(Duration d) {
    final totalSeconds = d.inSeconds < 0 ? 0 : d.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  /// Releases audio streams, timers, notification state, and the `AudioPlayer`.
  Future<void> disposePlayerResources() async {
    _loadGeneration++;
    _cancelActiveDownloadToken();
    _isDownloading = false;
    _downloadProgress = null;
    _downloadedBytes = 0;
    _totalBytes = 0;
    _singleVerseMode = false;
    _targetVerseTiming = null;
    _playingVerseNumber = null;
    _currentAssetPath = null;
    _currentFilePath = null;
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerMinutes = 0;
    _sleepTimerEndsAt = null;

    await _playingSub?.cancel();
    await _playerStateSub?.cancel();
    await _positionSub?.cancel();
    await _durationSub?.cancel();
    await _speedSub?.cancel();

    _playingSub = null;
    _playerStateSub = null;
    _positionSub = null;
    _durationSub = null;
    _speedSub = null;
    _streamsBound = false;

    _audioHandler?.clearNotificationState();

    final player = _player;
    _player = null;
    _hasSource = false;
    _isPlaying = false;
    _isLoading = false;
    _audioSessionConfigured = false;
    if (player != null) {
      try {
        await player.dispose();
      } catch (_) {
        // Ignore disposal errors in tests without platform channels.
      }
    }
  }

  /// Downloads multiple surahs in batch into internal app storage with progress callbacks.
  Future<void> downloadSurahsBatch(
    List<int> surahNumbers, {
    required Function(int completed, int total, String currentSurahName) onProgress,
  }) async {
    int completed = 0;
    final total = surahNumbers.length;
    for (final num in surahNumbers) {
      if (LocalAudioPathService.instance.isSurahDownloadedSync(num)) {
        completed++;
        onProgress(completed, total, QuranDataService.instance.getSurahByNumber(num)?.nameArabic ?? '');
        continue;
      }
      final surah = QuranDataService.instance.getSurahByNumber(num);
      if (surah == null) continue;

      onProgress(completed, total, surah.nameArabic);
      try {
        await loadSurah(surah, autoPlay: false, downloadIfMissing: true);
      } catch (_) {}
      completed++;
    }
    onProgress(total, total, 'اكتمل التحميل');
  }

  @override
  void dispose() {
    unawaited(disposePlayerResources());
    super.dispose();
  }

  @visibleForTesting
  void setDioForTesting(Dio? dio) {
    _dio = dio;
  }

  @visibleForTesting
  void setAudioHandlerForTesting(QuranAudioHandler? handler) {
    _audioHandler = handler;
    _audioServiceInitAttempted = handler != null;
  }

  @visibleForTesting
  Future<void> resetForTesting() async {
    await disposePlayerResources();
    _dio = null;
    _audioHandler = null;
    _audioServiceInitAttempted = false;
    _notificationPermissionChecked = false;
    _notificationPermissionDenied = false;
    _currentSurah = null;
    _activeVerseNumber = null;
    _playingVerseNumber = null;
    playingVerseNotifier.value = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _speed = 1.0;
    _repeatMode = RepeatModeOption.off;
    _errorMessage = null;
    notifyListeners();
  }
}
