import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran/screens/mushaf_screen.dart';
import 'package:quran/services/quran_data_service.dart';
import 'package:quran/services/reading_preferences_service.dart';
import 'package:quran/theme/quran_theme.dart';
import 'package:quran/widgets/mushaf_page_text.dart';
import 'package:quran/widgets/mushaf_verse_marker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ReadingPreferencesService.instance.resetForTesting();
    await ReadingPreferencesService.instance.init(forceReload: true);
    await QuranDataService.instance.loadQuranData();
  });

  group('MushafTextHelper & Verse Markers', () {
    test('strips prepended Bismillah on verse 1 of surahs 2..114 except 1 and 9',
        () {
      final fatihaV1 = QuranDataService.instance.getVerse(1, 1)!;
      final baqarahV1 = QuranDataService.instance.getVerse(2, 1)!;
      final tinV1 = QuranDataService.instance.getVerse(95, 1)!;
      final qadrV1 = QuranDataService.instance.getVerse(97, 1)!;

      expect(
        MushafTextHelper.formatVerseDisplayText(
          fatihaV1,
          useUthmanicScript: true,
        ),
        contains('بِسْمِ'),
      );
      expect(
        MushafTextHelper.formatVerseDisplayText(
          baqarahV1,
          useUthmanicScript: true,
        ),
        'الٓمٓ',
      );
      expect(
        MushafTextHelper.formatVerseDisplayText(
          tinV1,
          useUthmanicScript: true,
        ),
        startsWith('وَٱلتِّينِ'),
      );
      expect(
        MushafTextHelper.formatVerseDisplayText(
          qadrV1,
          useUthmanicScript: true,
        ),
        startsWith('إِنَّآ'),
      );
    });

    test('highlights requested words in crimson (#B71C1C)', () {
      final spans = MushafTextHelper.buildHighlightedVerseSpans(
        verseText: 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
        baseStyle: const TextStyle(color: QuranTheme.mushafInk, fontSize: 22),
        highlightColor: QuranTheme.mushafCrimson,
        normalizedHighlightWords: {
          QuranDataService.normalizeArabic('رب'),
        },
      );

      final textSpans = spans.whereType<TextSpan>().toList();
      final highlighted = textSpans.where(
        (s) => s.style?.color == QuranTheme.mushafCrimson,
      );
      expect(highlighted, isNotEmpty);
      expect(highlighted.first.text, 'رَبِّ');
    });

    test('converts numbers to Arabic-Indic numerals cleanly', () {
      expect(toArabicIndicDigits(98), '٩٨');
      expect(toArabicIndicDigits(99), '٩٩');
      expect(toArabicIndicDigits(100), '١٠٠');
    });
  });

  group('MushafScreen Traditional Page UI', () {
    testWidgets(
      'renders cream paper, ornate verse markers, tap-to-toggle bars, and RTL swipe',
      (tester) async {
        final fatiha = QuranDataService.instance.getSurahByNumber(1)!;
        var currentSurah = fatiha;

        await tester.pumpWidget(
          MaterialApp(
            theme: QuranTheme.lightTheme,
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
            home: MushafScreen(
              surah: currentSurah,
              initialVerseNumber: 1,
              initialPageNumber: 1,
              fontSize: 22,
              isBookmarked: false,
              onBookmarkToggle: () {},
              onBackClick: () {},
              onOpenAudioPlayer: () {},
              onOpenSettings: () {},
              highlightedWords: const {'الله'},
              onSurahChanged: (s) => currentSurah = s,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Warm cream paper background & inline ornate verse medallions (١..٧)
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, QuranTheme.mushafPaperBackground);
        expect(find.byType(MushafVerseMarker), findsNWidgets(7));
        expect(find.text('١'), findsWidgets);

        // Bars start visible
        final topOpacityFinder = find.byType(AnimatedOpacity).first;
        expect(
          tester.widget<AnimatedOpacity>(topOpacityFinder).opacity,
          1.0,
        );

        // Tap the page running header / margin area to hide bars
        final pageRect = tester.getRect(find.byType(PageView));
        await tester.tapAt(Offset(pageRect.center.dx, pageRect.top + 84));
        await tester.pumpAndSettle();
        expect(
          tester.widget<AnimatedOpacity>(topOpacityFinder).opacity,
          0.0,
        );

        // Tap again to show bars
        await tester.tapAt(Offset(pageRect.center.dx, pageRect.top + 84));
        await tester.pumpAndSettle();
        expect(
          tester.widget<AnimatedOpacity>(topOpacityFinder).opacity,
          1.0,
        );

        // Swipe horizontally (RTL: fling left->right to turn to page 2)
        await tester.fling(find.byType(PageView), const Offset(500, 0), 1000);
        await tester.pumpAndSettle();

        expect(find.textContaining('صفحة 2'), findsOneWidget);
        expect(
          ReadingPreferencesService.instance.lastReadPosition.pageNumber,
          2,
        );
        expect(currentSurah.number, 2);
      },
    );
  });
}
