import 'package:flutter/material.dart';
import '../../../models/surah.dart';
import '../../../models/verse.dart';
import '../../../services/quran_audio_controller.dart';
import '../../../services/quran_data_service.dart';
import '../../../services/sqlite_quran_service.dart';
import '../../../theme/quran_theme.dart';
import '../../../widgets/mushaf_page_text.dart';
import '../../../widgets/mushaf_verse_marker.dart';

/// SQLite-driven Mushaf page view widget rendering Uthmanic Hafs script directly
/// from [assets/data/quran.db] on a warm cream paper background (`#FAF6EE`),
/// with optimized isolate-rebuilds on active playing verse changes to prevent flickering.
class MushafPageViewWidget extends StatelessWidget {
  final int pageNumber;
  final double fontSize;
  final bool isDark;
  final int activeSurahNumber;
  final int activeVerseNumber;
  final int? playingVerseNumber;
  final ValueChanged<Verse>? onVerseTap;

  const MushafPageViewWidget({
    super.key,
    required this.pageNumber,
    required this.fontSize,
    required this.isDark,
    required this.activeSurahNumber,
    required this.activeVerseNumber,
    this.playingVerseNumber,
    this.onVerseTap,
  });

  @override
  Widget build(BuildContext context) {
    final paperColor = isDark
        ? QuranTheme.mushafDarkPaper
        : QuranTheme.mushafPaperBackground; // #FAF6EE / #FAF7F2
    final inkColor = isDark
        ? QuranTheme.mushafDarkInk
        : QuranTheme.mushafInk;

    return FutureBuilder<List<Verse>>(
      future: SqliteQuranService.instance.getVersesByPage(pageNumber),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            color: paperColor,
            child: Center(
              child: CircularProgressIndicator(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          );
        }

        final pageVerses = (snapshot.data != null && snapshot.data!.isNotEmpty)
            ? snapshot.data!
            : QuranDataService.instance.getVersesByPage(pageNumber);

        if (pageVerses.isEmpty) {
          return Container(
            color: paperColor,
            alignment: Alignment.center,
            child: Text(
              'جاري تحميل آيات الصفحة من قاعدة البيانات...',
              style: TextStyle(
                fontFamily: 'Amiri',
                color: inkColor.withValues(alpha: 0.7),
              ),
            ),
          );
        }

        final sections = _groupVersesBySurah(pageVerses);

        return Container(
          color: paperColor,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final section in sections) ...[
                  if (section.startsSurah && section.surah != null)
                    MushafSurahHeader(
                      surah: section.surah!,
                      fontSize: fontSize,
                      isDark: isDark,
                    ),
                  ListenableBuilder(
                    listenable: QuranAudioController.instance.playingVerseNotifier,
                    builder: (context, _) {
                      final playingVerse = QuranAudioController.instance.playingVerseNotifier.value ?? playingVerseNumber;
                      final isPlayingThisSurah = QuranAudioController.instance.currentSurah?.number == section.surahNumber;
                      return MushafContinuousTextBlock(
                        verses: section.verses,
                        fontSize: fontSize,
                        useUthmanicScript: true,
                        textColor: inkColor,
                        highlightColor: const Color(0xFFB71C1C), // Deep crimson red
                        isDark: isDark,
                        activeVerseNumber: activeVerseNumber,
                        activeSurahNumber: activeSurahNumber,
                        playingVerseNumber: isPlayingThisSurah ? playingVerse : null,
                        onVerseTap: onVerseTap,
                        onVerseMarkerTap: onVerseTap,
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  List<_PageSurahSection> _groupVersesBySurah(List<Verse> pageVerses) {
    final sections = <_PageSurahSection>[];
    final quranService = QuranDataService.instance;
    for (final verse in pageVerses) {
      if (sections.isEmpty || sections.last.surahNumber != verse.surahNumber) {
        sections.add(
          _PageSurahSection(
            surahNumber: verse.surahNumber,
            surah: quranService.getSurahByNumber(verse.surahNumber),
            verses: [verse],
          ),
        );
      } else {
        sections.last.verses.add(verse);
      }
    }
    return sections;
  }
}

class _PageSurahSection {
  final int surahNumber;
  final Surah? surah;
  final List<Verse> verses;

  _PageSurahSection({
    required this.surahNumber,
    required this.surah,
    required this.verses,
  });

  bool get startsSurah => verses.isNotEmpty && verses.first.numberInSurah == 1;
}
