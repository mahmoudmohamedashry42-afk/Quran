import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran/services/asset_audio_service.dart';
import 'package:quran/services/local_audio_path_service.dart';
import 'package:quran/services/quran_audio_controller.dart';
import 'package:quran/services/quran_audio_handler.dart';
import 'package:quran/services/quran_data_service.dart';
import 'package:quran/services/verse_timing_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioPlayer implements AudioPlayer {
  final _playingController = StreamController<bool>.broadcast();
  final _playerStateController = StreamController<PlayerState>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _durationController = StreamController<Duration?>.broadcast();
  final _speedController = StreamController<double>.broadcast();

  bool _playing = false;
  Duration _position = Duration.zero;
  final Duration _duration = const Duration(minutes: 2);
  double _speed = 1.0;
  AudioSource? lastSource;

  @override
  bool get playing => _playing;

  @override
  double get speed => _speed;

  @override
  Stream<bool> get playingStream => _playingController.stream;

  @override
  Stream<PlayerState> get playerStateStream => _playerStateController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration?> get durationStream => _durationController.stream;

  @override
  Stream<double> get speedStream => _speedController.stream;

  @override
  Future<Duration?> setAudioSource(
    AudioSource source, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
  }) async {
    lastSource = source;
    _position = initialPosition ?? Duration.zero;
    _durationController.add(_duration);
    _positionController.add(_position);
    return _duration;
  }

  @override
  Future<void> play() async {
    _playing = true;
    _playingController.add(true);
  }

  @override
  Future<void> pause() async {
    _playing = false;
    _playingController.add(false);
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    _position = position ?? Duration.zero;
    _positionController.add(_position);
  }

  @override
  Future<void> setSpeed(double speed) async {
    _speed = speed;
    _speedController.add(speed);
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {}

  void emitPosition(Duration pos) {
    _position = pos;
    _positionController.add(pos);
  }

  @override
  Future<void> dispose() async {
    await _playingController.close();
    await _playerStateController.close();
    await _positionController.close();
    await _durationController.close();
    await _speedController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await QuranDataService.instance.loadQuranData();
    await VerseTimingService.instance.loadTimings();
    AssetAudioService.instance.resetForTesting();
    LocalAudioPathService.instance.resetIndexForTesting();
  });

  tearDown(() {
    AssetAudioService.instance.resetForTesting();
    LocalAudioPathService.instance.resetIndexForTesting();
  });

  test('AssetAudioService maps compressed audio files under assets/audio/', () {
    final service = AssetAudioService.instance;
    service.loadAssetPathsForTesting([
      'assets/data/quran_data.json',
      'assets/audio/.gitkeep',
      'assets/audio/001.mp3',
      'assets/audio/002-سورة_البقرة_المصحف_المرتل.mp3',
      'assets/audio/114.m4a',
    ]);

    expect(service.hasAssetForSurah(1), isTrue);
    expect(service.getAssetPathForSurah(1), 'assets/audio/001.mp3');
    expect(
      service.getAssetPathForSurah(2),
      'assets/audio/002-سورة_البقرة_المصحف_المرتل.mp3',
    );
    expect(service.getAssetPathForSurah(114), 'assets/audio/114.m4a');
    expect(service.hasAssetForSurah(3), isFalse);
    expect(service.bundledSurahNumbers, {1, 2, 114});
  });

  test(
      'QuranAudioController plays bundled assets/audio/ via AudioSource.asset and syncs media notification',
      () async {
    final assetService = AssetAudioService.instance;
    assetService.loadAssetPathsForTesting([
      'assets/audio/001.mp3',
      'assets/audio/002.mp3',
    ]);

    late QuranAudioController controller;
    final handler = QuranAudioHandler(
      onPlay: () => controller.play(),
      onPause: () => controller.pause(),
      onStop: () => controller.stop(),
      onSeek: (p) => controller.seekTo(p),
      onSkipToNext: () async => controller.playNextSurah(),
      onSkipToPrevious: () async => controller.playPreviousSurah(),
      onFastForward: () => controller.skipForward(),
      onRewind: () => controller.skipBackward(),
      onSetSpeed: (s) => controller.setSpeed(s),
      onSetRepeatMode: (_) async {},
    );

    final fakePlayer = _FakeAudioPlayer();
    controller = QuranAudioController.forTesting(
      player: fakePlayer,
      assetAudioService: assetService,
      audioHandler: handler,
    );

    final fatiha = QuranDataService.instance.getSurahByNumber(1)!;
    final verse5 = QuranDataService.instance.getVerse(1, 5)!;

    // Tap-to-play verse 5 from bundled assets/audio/001.mp3
    final ok = await controller.playFromVerse(fatiha, verse5, continuous: true);
    expect(ok, isTrue);
    expect(controller.isPlayingFromBundledAsset, isTrue);
    expect(controller.currentAssetPath, 'assets/audio/001.mp3');
    expect(fakePlayer.lastSource, isA<AudioSource>());

    // Notification metadata reflects active surah & verse + reciter
    expect(handler.mediaItem.value?.title, contains('سورة الفاتحة'));
    expect(handler.mediaItem.value?.title, contains('آية ٥'));
    expect(handler.mediaItem.value?.artist, 'الشيخ محمد صديق المنشاوي');
    expect(handler.currentPlaybackState.playing, isTrue);
    expect(
      handler.currentPlaybackState.processingState,
      AudioProcessingState.ready,
    );

    // Media notification SkipToNext switches to Surah 2 (002.mp3)
    await handler.skipToNext();
    expect(controller.currentSurah?.number, 2);
    expect(controller.currentAssetPath, 'assets/audio/002.mp3');
    expect(handler.mediaItem.value?.title, contains('سورة البقرة'));

    // Media notification Pause updates controller & clears verse highlight
    await handler.pause();
    expect(controller.isPlaying, isFalse);
    expect(controller.playingVerseNumber, isNull);
    expect(handler.currentPlaybackState.playing, isFalse);

    // Media notification Stop clears notification metadata & state
    await handler.stop();
    expect(handler.mediaItem.value, isNull);
    expect(
      handler.currentPlaybackState.processingState,
      AudioProcessingState.idle,
    );

    await controller.disposePlayerResources();
  });
}
