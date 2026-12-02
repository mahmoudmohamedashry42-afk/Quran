import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran/main.dart';
import 'package:quran/models/quran_models.dart';
import 'package:quran/models/surah.dart';
import 'package:quran/services/local_audio_path_service.dart';
import 'package:quran/services/quran_audio_controller.dart';
import 'package:quran/services/quran_data_service.dart';
import 'package:quran/services/reading_preferences_service.dart';
import 'package:quran/services/verse_timing_service.dart';
import 'package:quran/widgets/app_logo.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHttpClientAdapter implements HttpClientAdapter {
  int requestCount = 0;
  final Future<ResponseBody> Function(RequestOptions options) onFetch;

  _FakeHttpClientAdapter(this.onFetch);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requestCount++;
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

class _FakeAudioPlayer implements AudioPlayer {
  final _playingController = StreamController<bool>.broadcast();
  final _playerStateController = StreamController<PlayerState>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _durationController = StreamController<Duration?>.broadcast();
  final _speedController = StreamController<double>.broadcast();

  bool _playing = false;
  Duration _position = Duration.zero;
  final Duration _duration = const Duration(minutes: 5);
  double _speed = 1.0;
  LoopMode _loopMode = LoopMode.off;
  AudioSource? lastSource;
  bool disposed = false;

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
  bool get playing => _playing;

  @override
  Duration get position => _position;

  @override
  Duration? get duration => _duration;

  @override
  double get speed => _speed;

  @override
  LoopMode get loopMode => _loopMode;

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
    _playerStateController.add(PlayerState(_playing, ProcessingState.ready));
    return _duration;
  }

  @override
  Future<void> play() async {
    _playing = true;
    _playingController.add(true);
    _playerStateController.add(PlayerState(true, ProcessingState.ready));
  }

  @override
  Future<void> pause() async {
    _playing = false;
    _playingController.add(false);
    _playerStateController.add(PlayerState(false, ProcessingState.ready));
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
  Future<void> setLoopMode(LoopMode mode) async {
    _loopMode = mode;
  }

  void simulateCompletion() {
    _playerStateController.add(
      PlayerState(_playing, ProcessingState.completed),
    );
  }

  @override
  Future<void> dispose() async {
    disposed = true;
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

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ReadingPreferencesService.instance.resetForTesting();
    await ReadingPreferencesService.instance.init(forceReload: true);
    await QuranDataService.instance.loadQuranData();
    await VerseTimingService.instance.loadTimings();
    await QuranAudioController.instance.resetForTesting();
    LocalAudioPathService.instance.resetIndexForTesting();
    tempDir = await Directory.systemTemp.createTemp('quran_stage3_test_');
    LocalAudioPathService.instance.testAudioDirectory = tempDir;
  });

  tearDown(() async {
    await QuranAudioController.instance.resetForTesting();
    LocalAudioPathService.instance.resetIndexForTesting();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('QuranAudioController', () {
    test('handles missing local file when downloadIfMissing is false', () async {
      final fakePlayer = _FakeAudioPlayer();
      final controller = QuranAudioController.forTesting(player: fakePlayer);

      final fatiha = QuranDataService.instance.getSurahByNumber(1)!;
      final loaded = await controller.loadSurah(
        fatiha,
        autoPlay: false,
        downloadIfMissing: false,
      );

      expect(loaded, isFalse);
      expect(controller.hasSource, isFalse);
      expect(controller.isPlaying, isFalse);
      expect(controller.errorMessage, isNotNull);
      expect(controller.errorMessage, contains('سورة الفاتحة'));

      await controller.disposePlayerResources();
    });

    test('handles missing audioUrl gracefully with clear Arabic message',
        () async {
      final fakePlayer = _FakeAudioPlayer();
      final controller = QuranAudioController.forTesting(player: fakePlayer);

      const surahWithoutUrl = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameEnglish: 'Al-Fatiha',
        revelationType: 'مكية',
        verseCount: 7,
        audioUrl: null,
      );

      final loaded = await controller.loadSurah(
        surahWithoutUrl,
        autoPlay: true,
        downloadIfMissing: true,
      );

      expect(loaded, isFalse);
      expect(controller.isDownloading, isFalse);
      expect(controller.errorMessage, contains('رابط التلاوة غير متوفر'));

      await controller.disposePlayerResources();
    });

    test('handles offline error on first download and cleans up .part file',
        () async {
      final dio = Dio();
      dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          message: 'No internet',
        );
      });

      final fakePlayer = _FakeAudioPlayer();
      final controller = QuranAudioController.forTesting(
        player: fakePlayer,
        dio: dio,
      );

      final fatiha = QuranDataService.instance.getSurahByNumber(1)!;
      final loaded = await controller.loadSurah(
        fatiha,
        autoPlay: true,
        downloadIfMissing: true,
      );

      expect(loaded, isFalse);
      expect(controller.isDownloading, isFalse);
      expect(controller.errorMessage, contains('لا يوجد اتصال بالإنترنت'));
      final partFile = File(
        '${tempDir.path}${Platform.pathSeparator}001.mp3.part',
      );
      expect(await partFile.exists(), isFalse);

      await controller.disposePlayerResources();
    });

    test('downloads once via dio and plays offline on subsequent visits',
        () async {
      final dio = Dio();
      final adapter = _FakeHttpClientAdapter((options) async {
        final bytes = Uint8List.fromList(List<int>.filled(1024, 7));
        return ResponseBody.fromBytes(
          bytes,
          200,
          headers: {
            Headers.contentLengthHeader: ['${bytes.length}'],
          },
        );
      });
      dio.httpClientAdapter = adapter;

      final fakePlayer = _FakeAudioPlayer();
      final controller = QuranAudioController.forTesting(
        player: fakePlayer,
        dio: dio,
      );

      final fatiha = QuranDataService.instance.getSurahByNumber(1)!;
      final firstLoad = await controller.loadSurah(
        fatiha,
        autoPlay: true,
        downloadIfMissing: true,
      );

      expect(firstLoad, isTrue);
      expect(adapter.requestCount, 1);
      expect(controller.hasSource, isTrue);
      expect(controller.isDownloading, isFalse);
      expect(
        await LocalAudioPathService.instance.isSurahAudioAvailable(1),
        isTrue,
      );

      // Simulate offline mode on subsequent visit: Dio must NOT be called again.
      dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        throw StateError('Network should not be called when already cached');
      });
      final secondLoad = await controller.loadSurah(
        fatiha,
        autoPlay: true,
        downloadIfMissing: true,
      );
      expect(secondLoad, isTrue);
      expect(controller.hasSource, isTrue);

      await controller.disposePlayerResources();
    });

    test(
      'supports play/pause, seek, +/-10s, speed, repeat, and auto-next surah',
      () async {
        final mp3One = File('${tempDir.path}${Platform.pathSeparator}001.mp3');
        final mp3Two = File('${tempDir.path}${Platform.pathSeparator}002.mp3');
        await mp3One.writeAsBytes(const [1, 2, 3]);
        await mp3Two.writeAsBytes(const [4, 5, 6]);

        final fakePlayer = _FakeAudioPlayer();
        final controller = QuranAudioController.forTesting(player: fakePlayer);

        final fatiha = QuranDataService.instance.getSurahByNumber(1)!;
        final loaded = await controller.loadSurah(fatiha, autoPlay: true);

        expect(loaded, isTrue);
        expect(controller.hasSource, isTrue);
        expect(controller.errorMessage, isNull);
        expect(controller.currentFilePath, mp3One.path);

        await Future<void>.delayed(Duration.zero);
        expect(controller.isPlaying, isTrue);

        // Skip +10s and -10s
        await controller.skipForward();
        expect(controller.position, const Duration(seconds: 10));
        await controller.skipBackward(offset: const Duration(seconds: 4));
        expect(controller.position, const Duration(seconds: 6));

        // Seek by progress
        await controller.seekToProgress(0.5);
        expect(controller.position, const Duration(minutes: 2, seconds: 30));

        // Speed cycling
        await controller.cycleSpeed();
        expect(controller.speed, 1.25);
        expect(controller.speedLabel, '1.25x');

        // Repeat cycling: off -> repeatVerse -> repeatSurah -> off
        await controller.cycleRepeatMode();
        expect(controller.repeatMode, RepeatModeOption.repeatVerse);
        expect(controller.repeatModeLabel, 'تكرار الآية');
        await controller.cycleRepeatMode();
        expect(controller.repeatMode, RepeatModeOption.repeatSurah);
        expect(controller.repeatModeLabel, 'تكرار السورة');
        await controller.cycleRepeatMode();
        expect(controller.repeatMode, RepeatModeOption.off);

        // Auto-transition to surah 2 on completion
        fakePlayer.simulateCompletion();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(controller.currentSurah?.number, 2);
        expect(controller.currentFilePath, mp3Two.path);

        // Previous surah button action
        final movedPrev = await controller.playPreviousSurah();
        expect(movedPrev, isTrue);
        expect(controller.currentSurah?.number, 1);

        await controller.disposePlayerResources();
        expect(fakePlayer.disposed, isTrue);
      },
    );

    test('formatDuration formats MM:SS and HH:MM:SS cleanly', () {
      expect(
        QuranAudioController.formatDuration(
          const Duration(minutes: 4, seconds: 9),
        ),
        '04:09',
      );
      expect(
        QuranAudioController.formatDuration(
          const Duration(hours: 1, minutes: 5, seconds: 3),
        ),
        '01:05:03',
      );
    });
  });

  group('Stage 3 Audio UI Integration', () {
    testWidgets(
      'AudioPlayerScreen renders AppLogo artwork, controls, and offline error notice without file picker',
      (tester) async {
        final offlineDio = Dio();
        offlineDio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        });
        QuranAudioController.instance.setDioForTesting(offlineDio);

        await tester.pumpWidget(const QuranApp());
        await tester.pumpAndSettle();

        // Tap play button on Surah Al-Fatiha from HomeScreen
        await tester.tap(find.byIcon(Icons.play_arrow).first);
        await tester.pump();
        await tester.pump();
        for (var i = 0;
            i < 20 && QuranAudioController.instance.isLoading;
            i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pumpAndSettle();

        expect(QuranAudioController.instance.isLoading, isFalse);
        expect(find.text('مشغل التلاوة'), findsOneWidget);
        expect(find.text('الشيخ محمد صديق المنشاوي'), findsOneWidget);
        expect(find.byType(AppLogo), findsOneWidget);
        expect(find.textContaining('لا يوجد اتصال بالإنترنت'), findsOneWidget);
        expect(find.text('تحميل / إعادة المحاولة'), findsOneWidget);
        expect(find.byIcon(Icons.folder_open), findsNothing);

        // Test Repeat and Speed option toggles
        final repeatBtn = find.text('التكرار: إيقاف');
        await tester.ensureVisible(repeatBtn);
        await tester.tap(repeatBtn);
        await tester.pumpAndSettle();
        expect(find.text('التكرار: تكرار الآية'), findsOneWidget);

        await tester.tap(find.text('التكرار: تكرار الآية'));
        await tester.pumpAndSettle();
        expect(find.text('التكرار: تكرار السورة'), findsOneWidget);

        final speedBtn = find.text('السرعة: 1.0x');
        await tester.ensureVisible(speedBtn);
        await tester.tap(speedBtn);
        await tester.pumpAndSettle();
        expect(find.text('السرعة: 1.25x'), findsOneWidget);
      },
    );
  });
}
