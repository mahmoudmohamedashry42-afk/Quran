import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran/main.dart';
import 'package:quran/services/asset_audio_service.dart';
import 'package:quran/services/quran_data_service.dart';
import 'package:quran/services/reading_preferences_service.dart';
import 'package:quran/services/verse_timing_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ReadingPreferencesService.instance.resetForTesting();
    await ReadingPreferencesService.instance.init(forceReload: true);
    await QuranDataService.instance.loadQuranData();
    await VerseTimingService.instance.loadTimings();
    await AssetAudioService.instance.init();
  });

  group('ReadingPreferencesService', () {
    test('persists and restores last read position and bookmarks', () async {
      final prefs = ReadingPreferencesService.instance;
      expect(prefs.lastReadPosition.surahNumber, 1);
      expect(prefs.lastReadPosition.verseNumber, 1);
      expect(prefs.lastReadPosition.pageNumber, 1);

      await prefs.saveLastReadPosition(
        surahNumber: 2,
        verseNumber: 255,
        pageNumber: 42,
      );

      final baqarah = QuranDataService.instance.getSurahByNumber(2)!;
      final kursi = QuranDataService.instance.getVerse(2, 255)!;

      final addedSurah = await prefs.toggleSurahBookmark(baqarah);
      final addedVerse = await prefs.toggleVerseBookmark(baqarah, kursi);
      expect(addedSurah, isTrue);
      expect(addedVerse, isTrue);

      await prefs.setFontSize(26.0);
      await prefs.setThemeMode('sepia');
      await prefs.setUseUthmanicScript(false);

      // Re-initialize from SharedPreferences to verify persistence across restarts.
      prefs.resetForTesting();
      await prefs.init(forceReload: true);

      expect(prefs.lastReadPosition.surahNumber, 2);
      expect(prefs.lastReadPosition.verseNumber, 255);
      expect(prefs.lastReadPosition.pageNumber, 42);
      expect(prefs.isSurahBookmarked(2), isTrue);
      expect(prefs.isVerseBookmarked(2, 255), isTrue);
      expect(prefs.bookmarks.length, 2);
      expect(prefs.fontSize, 26.0);
      expect(prefs.themeMode, 'sepia');
      expect(prefs.useUthmanicScript, isFalse);

      await prefs.toggleVerseBookmark(baqarah, kursi);
      expect(prefs.isVerseBookmarked(2, 255), isFalse);
      expect(prefs.bookmarks.length, 1);
    });
  });

  group('Stage 2 UI & Navigation', () {
    testWidgets(
      'supports offline verse search, Mushaf navigation, bookmarks, and Continue Reading',
      (tester) async {
        await tester.pumpWidget(const QuranApp(showSplash: false));
        await tester.pumpAndSettle();

        // Search for a verse keyword without diacritics.
        await tester.enterText(find.byType(TextField), 'كرسيه');
        await tester.pumpAndSettle();

        expect(find.textContaining('آية 255'), findsWidgets);

        // Tap the verse result to open MushafScreen directly at Al-Baqarah 255.
        await tester.tap(find.textContaining('آية 255').first);
        await tester.pumpAndSettle();

        expect(find.text('البقرة'), findsOneWidget);
        expect(find.textContaining('آية 255'), findsOneWidget);

        // Verify ReadingPosition was persisted.
        expect(
          ReadingPreferencesService.instance.lastReadPosition.surahNumber,
          2,
        );
        expect(
          ReadingPreferencesService.instance.lastReadPosition.verseNumber,
          255,
        );

        // Toggle Surah bookmark star in MushafScreen top bar.
        await tester.tap(find.text('☆'));
        await tester.pumpAndSettle();
        expect(find.text('★'), findsOneWidget);
        expect(
          ReadingPreferencesService.instance.isSurahBookmarked(2),
          isTrue,
        );

        // Navigate back to HomeScreen and verify Continue Reading card reflects Al-Baqarah 255.
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();

        expect(find.textContaining('سورة البقرة - آية 255'), findsOneWidget);

        // Switch to Juz tab and verify 30 Juzs are accessible.
        await tester.tap(find.text('الأجزاء'));
        await tester.pumpAndSettle();
        expect(find.text('الجزء 1'), findsOneWidget);

        // Switch to Bookmarks tab and verify saved bookmark appears.
        await tester.tap(find.text('العلامات'));
        await tester.pumpAndSettle();
        expect(find.text('سورة البقرة'), findsOneWidget);
      },
    );
  });
}
