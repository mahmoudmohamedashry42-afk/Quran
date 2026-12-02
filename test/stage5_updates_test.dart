import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran/main.dart';
import 'package:quran/models/quran_models.dart';
import 'package:quran/screens/mushaf_screen.dart';
import 'package:quran/services/local_audio_path_service.dart';
import 'package:quran/services/quran_audio_controller.dart';
import 'package:quran/services/quran_data_service.dart';
import 'package:quran/services/reading_preferences_service.dart';
import 'package:quran/services/remote_config_service.dart';
import 'package:quran/services/verse_timing_service.dart';
import 'package:quran/theme/quran_theme.dart';
import 'package:quran/widgets/app_logo.dart';
import 'package:quran/widgets/mushaf_verse_marker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHttpClientAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) onFetch;

  _FakeHttpClientAdapter(this.onFetch);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      onFetch(options);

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
  final Duration _duration = const Duration(minutes: 2);
  double _speed = 1.0;
  LoopMode _loopMode = LoopMode.off;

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
  Future<void> setLoopMode(LoopMode mode) async {
    _loopMode = mode;
  }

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

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ReadingPreferencesService.instance.resetForTesting();
    await ReadingPreferencesService.instance.init(forceReload: true);
    await QuranDataService.instance.loadQuranData();
    await VerseTimingService.instance.loadTimings();
    await QuranAudioController.instance.resetForTesting();
    LocalAudioPathService.instance.resetIndexForTesting();
    tempDir = await Directory.systemTemp.createTemp('quran_stage5_test_');
    LocalAudioPathService.instance.testAudioDirectory = tempDir;
    RemoteConfigService.instance.testCacheDirectory = tempDir;
  });

  tearDown(() async {
    await QuranAudioController.instance.resetForTesting();
    LocalAudioPathService.instance.resetIndexForTesting();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('VerseTimingService loads 114 surahs and resolves active verse accurately',
      () {
    final service = VerseTimingService.instance;
    expect(service.isLoaded, isTrue);

    final fatihaTimings = service.getTimingsForSurah(1);
    expect(fatihaTimings.length, 7);

    final v5 = service.getTimingForVerse(1, 5)!;
    expect(v5.startMs, 26082);
    expect(v5.endMs, 32334);

    // Before verse 1 starts (Isti'adha)
    expect(
      service.getActiveVerseAtPosition(1, const Duration(milliseconds: 2000)),
      isNull,
    );
    // Inside verse 5
    expect(
      service.getActiveVerseAtPosition(1, const Duration(milliseconds: 28000)),
      5,
    );
    // Fallback proportional estimation when timing entry is missing (e.g. Surah 9 missing verse)
    final baqarah = QuranDataService.instance.getSurahByNumber(2)!;
    final fallbackTiming = service.getTimingForVerse(
      999,
      2,
      fallbackSurahDuration: const Duration(seconds: 60),
      surah: baqarah,
    );
    expect(fallbackTiming, isNotNull);
    expect(fallbackTiming!.endMs, greaterThan(fallbackTiming.startMs));
  });

  testWidgets(
      'SplashScreen displays AppLogo, initializes offline, and hides greeting',
      (tester) async {
    await tester.pumpWidget(const QuranApp(showSplash: true));

    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsOneWidget);

    await tester.pumpAndSettle();

    expect(find.textContaining('صباح الخير'), findsNothing);
    expect(find.text('الفاتحة'), findsOneWidget);
  });

  testWidgets(
      'Surah download icon hides once downloaded and persists across restarts',
      (tester) async {
    final dio = Dio();
    dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
      final bytes = Uint8List.fromList(List<int>.filled(512, 5));
      return ResponseBody.fromBytes(
        bytes,
        200,
        headers: {
          Headers.contentLengthHeader: ['${bytes.length}'],
        },
      );
    });
    QuranAudioController.instance.setDioForTesting(dio);

    await tester.pumpWidget(const QuranApp(showSplash: false));
    await tester.pumpAndSettle();

    final fatihaTile = find.ancestor(
      of: find.text('الفاتحة'),
      matching: find.byType(ListTile),
    );
    final fatihaDownloadBtn = find.descendant(
      of: fatihaTile,
      matching: find.byIcon(Icons.download_for_offline_outlined),
    );
    expect(fatihaDownloadBtn, findsOneWidget);

    await tester.tap(fatihaDownloadBtn);
    await tester.pump();
    await tester.pump();
    for (var i = 0;
        i < 30 &&
            (QuranAudioController.instance.isLoading ||
                QuranAudioController.instance.isDownloading);
        i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();

    expect(fatihaDownloadBtn, findsNothing);
    final baqarahTile = find.ancestor(
      of: find.text('البقرة'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(
        of: baqarahTile,
        matching: find.byIcon(Icons.download_for_offline_outlined),
      ),
      findsOneWidget,
    );

    LocalAudioPathService.instance.resetIndexForTesting();
    LocalAudioPathService.instance.testAudioDirectory = tempDir;
    await LocalAudioPathService.instance.initDownloadedIndex(forceReload: true);
    expect(LocalAudioPathService.instance.isSurahDownloadedSync(1), isTrue);
    expect(LocalAudioPathService.instance.isSurahDownloadedSync(2), isFalse);
  });

  test(
      'playFromVerse seeks to verse startMs, pauses at endMs, repeats verse, and tracks active highlight',
      () async {
    final fatihaFile = File('${tempDir.path}${Platform.pathSeparator}001.mp3');
    await fatihaFile.writeAsBytes(List<int>.filled(256, 3));

    final fakePlayer = _FakeAudioPlayer();
    final controller = QuranAudioController.forTesting(player: fakePlayer);
    final fatiha = QuranDataService.instance.getSurahByNumber(1)!;
    final verse5 = QuranDataService.instance.getVerse(1, 5)!;

    // 1. Single-verse mode seeks to exact startMs (26082ms) and highlights verse 5
    final ok = await controller.playFromVerse(fatiha, verse5);
    expect(ok, isTrue);
    expect(controller.position, const Duration(milliseconds: 26082));
    expect(controller.playingVerseNumber, 5);
    expect(controller.isPlaying, isTrue);

    // 2. Reaching endMs (32334ms) in single-verse mode pauses cleanly and clears highlight
    fakePlayer.emitPosition(const Duration(milliseconds: 32400));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.isPlaying, isFalse);
    expect(controller.playingVerseNumber, isNull);

    // 3. Repeat-verse mode loops back to startMs when reaching endMs
    await controller.setRepeatMode(RepeatModeOption.repeatVerse);
    await controller.playFromVerse(fatiha, verse5);
    fakePlayer.emitPosition(const Duration(milliseconds: 32400));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.isPlaying, isTrue);
    expect(controller.position, const Duration(milliseconds: 26082));
    expect(controller.playingVerseNumber, 5);

    // 4. Continuous playback updates active verse highlight dynamically and clears on pause
    await controller.setRepeatMode(RepeatModeOption.off);
    controller.setContinuousMode(true);
    fakePlayer.emitPosition(const Duration(milliseconds: 35000)); // inside verse 6
    await Future<void>.delayed(Duration.zero);
    expect(controller.playingVerseNumber, 6);

    await controller.pause();
    expect(controller.playingVerseNumber, isNull);

    await controller.disposePlayerResources();
  });

  testWidgets(
      'tapping a verse marker on MushafScreen handles offline error cleanly',
      (tester) async {
    final offlineDio = Dio();
    offlineDio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    });
    QuranAudioController.instance.setDioForTesting(offlineDio);

    final fatiha = QuranDataService.instance.getSurahByNumber(1)!;

    await tester.pumpWidget(
      MaterialApp(
        theme: QuranTheme.lightTheme,
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        home: MushafScreen(
          surah: fatiha,
          initialVerseNumber: 1,
          initialPageNumber: 1,
          fontSize: 22,
          isBookmarked: false,
          onBookmarkToggle: () {},
          onBackClick: () {},
          onOpenAudioPlayer: () {},
          onOpenSettings: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final markers = find.byType(MushafVerseMarker);
    await tester.tap(markers.at(4));
    await tester.pump();
    await tester.pump();
    for (var i = 0;
        i < 30 &&
            (QuranAudioController.instance.isLoading ||
                QuranAudioController.instance.isDownloading);
        i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();

    expect(find.textContaining('آية 5'), findsOneWidget);
    expect(find.textContaining('لا يوجد اتصال بالإنترنت'), findsOneWidget);
  });
}
