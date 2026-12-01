import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran/main.dart';
import 'package:quran/services/asset_audio_service.dart';
import 'package:quran/services/local_audio_path_service.dart';
import 'package:quran/services/quran_data_service.dart';
import 'package:quran/services/reading_preferences_service.dart';
import 'package:quran/services/remote_config_service.dart';
import 'package:quran/services/verse_timing_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QuranDataService', () {
    setUp(() {
      QuranDataService.instance.reset();
    });

    test('loads all 114 surahs and 6236 verses from assets/data/quran_data.json',
        () async {
      final surahs = await QuranDataService.instance.loadQuranData();

      expect(QuranDataService.instance.isLoaded, isTrue);
      expect(surahs.length, 114);
      expect(QuranDataService.instance.juzs.length, 30);

      final totalVerses =
          surahs.fold<int>(0, (sum, s) => sum + s.verses.length);
      expect(totalVerses, 6236);

      final fatiha = QuranDataService.instance.getSurahByNumber(1);
      expect(fatiha, isNotNull);
      expect(fatiha!.nameArabic, 'الفاتحة');
      expect(fatiha.verseCount, 7);
      expect(fatiha.verses.first.textUthmani, isNotEmpty);
      expect(fatiha.verses.first.textPlain, isNotEmpty);
      expect(fatiha.verses.first.page, 1);
      expect(fatiha.verses.first.juz, 1);

      final baqarahVerse = QuranDataService.instance.getVerse(2, 255);
      expect(baqarahVerse, isNotNull);
      expect(baqarahVerse!.juz, 3);

      expect(QuranDataService.instance.getVersesByPage(1), isNotEmpty);
      expect(QuranDataService.instance.getVersesByJuz(30), isNotEmpty);

      final searchMatches = QuranDataService.instance.searchSurahs('الفاتحه');
      expect(searchMatches.any((s) => s.number == 1), isTrue);

      final verseSearch =
          QuranDataService.instance.searchVerses('كرسيه', limit: 5);
      expect(verseSearch, isNotEmpty);
      expect(verseSearch.any((v) => v.surahNumber == 2 && v.numberInSurah == 255), isTrue);
    });
  });

  group('LocalAudioPathService', () {
    late Directory tempDir;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      LocalAudioPathService.instance.resetIndexForTesting();
      tempDir = await Directory.systemTemp.createTemp('quran_audio_test_');
      LocalAudioPathService.instance.testAudioDirectory = tempDir;
    });

    tearDown(() async {
      LocalAudioPathService.instance.resetIndexForTesting();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('resolves standard surah MP3 filenames from internal app storage',
        () async {
      final service = LocalAudioPathService.instance;

      final fatihaFile = File(
        '${tempDir.path}${Platform.pathSeparator}001.mp3',
      );
      final nasFile = File(
        '${tempDir.path}${Platform.pathSeparator}114.mp3',
      );
      await fatihaFile.writeAsBytes(const [1, 2, 3]);
      await nasFile.writeAsBytes(const [4, 5, 6]);

      expect(await service.isSurahAudioAvailable(1), isTrue);
      expect(await service.isSurahAudioAvailable(114), isTrue);
      expect(await service.isSurahAudioAvailable(2), isFalse);

      final resolved1 = await service.resolveSurahAudioFile(1);
      expect(resolved1?.path, fatihaFile.path);

      final uri114 = await service.getSurahAudioUri(114);
      expect(uri114?.toFilePath(), nasFile.path);

      final available = await service.getAvailableSurahNumbers();
      expect(available, containsAll(<int>[1, 114]));
    });

    test('extractSurahNumberFromFileName validates 3-digit surah prefixes', () {
      expect(
        LocalAudioPathService.extractSurahNumberFromFileName(
          '001-سورة_الفاتحة_المصحف_المرتل.mp3',
        ),
        1,
      );
      expect(
        LocalAudioPathService.extractSurahNumberFromFileName('114.mp3'),
        114,
      );
      expect(
        LocalAudioPathService.extractSurahNumberFromFileName('000.mp3'),
        isNull,
      );
      expect(
        LocalAudioPathService.extractSurahNumberFromFileName('115.mp3'),
        isNull,
      );
      expect(
        LocalAudioPathService.extractSurahNumberFromFileName(
          'دعاء_ختم_القرآن.mp3',
        ),
        isNull,
      );
    });
  });

  testWidgets('QuranApp renders HomeScreen and navigates to MushafScreen',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final tempDir = Directory.systemTemp.createTempSync('quran_stage1_test_');
    addTearDown(() {
      LocalAudioPathService.instance.resetIndexForTesting();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    LocalAudioPathService.instance.testAudioDirectory = tempDir;
    RemoteConfigService.instance.testCacheDirectory = tempDir;

    await tester.runAsync(() async {
      ReadingPreferencesService.instance.resetForTesting();
      await ReadingPreferencesService.instance.init(forceReload: true);
      await QuranDataService.instance.loadQuranData();
      await VerseTimingService.instance.loadTimings();
      await AssetAudioService.instance.init();
      await LocalAudioPathService.instance.initDownloadedIndex(
        forceReload: true,
      );
    });

    await tester.pumpWidget(const QuranApp(showSplash: false));
    await tester.pumpAndSettle();

    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.text('الفاتحة'), findsOneWidget);

    await tester.tap(find.text('تابع القراءة'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.settings), findsOneWidget);
  });
}
