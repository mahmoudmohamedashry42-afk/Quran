import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models/verse.dart';
import '../services/quran_data_service.dart';
import '../theme/quran_theme.dart';
import 'mushaf_verse_marker.dart';

/// Utilities for formatting Uthmanic/plain Mushaf text, stripping duplicate
/// Bismillah prefixes on verse 1 of surahs 2..114 (except At-Tawbah), and
/// applying optional deep-crimson word/mark highlighting without breaking
/// Arabic cursive shaping.
class MushafTextHelper {
  static final RegExp _leadingBismillahUthmani = RegExp(
    r'^ب[\u0651\u0650]*سْ?مِ\s+ٱللَّهِ\s+ٱلرَّحْمَٰنِ\s+ٱلرَّحِيمِ\s*',
  );
  static final RegExp _leadingBismillahPlain = RegExp(
    r'^بسم الله الرحمن الرحيم\s*',
  );

  /// Uthmanic Sajda mark (`۩`) and optional pause/stop marks (`ۖ ۗ ۘ ۚ ۛ ۜ`).
  static final RegExp sajdaMarkRegex = RegExp(r'\u06E9');
  static final RegExp pauseMarkRegex = RegExp(r'[\u06D6-\u06DC\u06E9]');

  /// Divine reference words highlighted in deep crimson red (#C62828) as in traditional Tajweed Mushafs.
  static const Set<String> defaultDivineHighlightWords = {
    'الله',
    'رب',
    'ربي',
    'ربه',
    'ربك',
    'ربهم',
    'ربنا',
    'إله',
    'إلهكم',
    'إلهي',
  };

  /// Returns display-ready text for [verse], removing the prepended Bismillah
  /// from verse 1 of surahs 2..114 (excluding Surah 9) when the centered
  /// Bismillah header is rendered above the surah, and normalizing internal spacing.
  static String formatVerseDisplayText(
    Verse verse, {
    required bool useUthmanicScript,
  }) {
    final raw = verse.getText(uthmani: useUthmanicScript).trim();
    String cleaned;
    if (verse.numberInSurah == 1 &&
        verse.surahNumber != 1 &&
        verse.surahNumber != 9) {
      final stripped = useUthmanicScript
          ? raw.replaceFirst(_leadingBismillahUthmani, '')
          : raw.replaceFirst(_leadingBismillahPlain, '');
      cleaned = stripped.trim().isEmpty ? raw : stripped.trim();
    } else {
      cleaned = raw;
    }
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();

    if (useUthmanicScript && cleaned.contains('إِبْرَٰهِۦم')) {
      if (verse.surahNumber == 2) {
        cleaned = cleaned
            .replaceAll('إِبْرَٰهِۦمَ', 'إِبْرَٰهَٰـمَ')
            .replaceAll('إِبْرَٰهِۦمُ', 'إِبْرَٰهَٰـمُ')
            .replaceAll('إِبْرَٰهِۦمِ', 'إِبْرَٰهَٰـمِ');
      } else {
        cleaned = cleaned
            .replaceAll('إِبْرَٰهِۦمَ', 'إِبْرَٰهِيمَ')
            .replaceAll('إِبْرَٰهِۦمُ', 'إِبْرَٰهِيمُ')
            .replaceAll('إِبْرَٰهِۦمِ', 'إِبْرَٰهِيمِ');
      }
    }
    return cleaned;
  }

  /// Builds [TextSpan]s for a single [verseText] at whole-word boundaries so
  /// Arabic diacritics and ligatures remain intact, highlighting any word in
  /// [normalizedHighlightWords] or any Uthmanic sajda/pause mark in
  /// [highlightColor] (`#C62828` by default).
  static List<InlineSpan> buildHighlightedVerseSpans({
    required String verseText,
    required TextStyle baseStyle,
    required Color highlightColor,
    Set<String> normalizedHighlightWords = const {},
    bool highlightSajdaAndPauseMarks = true,
    bool isSelectedVerse = false,
    bool isPlayingVerse = false,
    GestureRecognizer? recognizer,
  }) {
    final Color? verseBg = isPlayingVerse
        ? const Color(0xFFFDE047).withValues(alpha: 0.38)
        : isSelectedVerse
            ? QuranTheme.primaryEmerald.withValues(alpha: 0.12)
            : null;
    final effectiveBase =
        verseBg != null ? baseStyle.copyWith(backgroundColor: verseBg) : baseStyle;

    if (normalizedHighlightWords.isEmpty && !highlightSajdaAndPauseMarks) {
      return [
        TextSpan(
          text: verseText,
          style: effectiveBase,
          recognizer: recognizer,
        ),
      ];
    }

    final words = verseText.split(' ');
    final spans = <InlineSpan>[];
    final plainBuffer = StringBuffer();

    void flushPlain() {
      if (plainBuffer.isNotEmpty) {
        spans.add(
          TextSpan(
            text: plainBuffer.toString(),
            style: effectiveBase,
            recognizer: recognizer,
          ),
        );
        plainBuffer.clear();
      }
    }

    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      final normalizedWord = QuranDataService.normalizeArabic(word);
      final isWordHighlighted = normalizedHighlightWords.isNotEmpty &&
          normalizedHighlightWords.any(
            (target) =>
                target.isNotEmpty &&
                (normalizedWord == target || normalizedWord.contains(target)),
          );
      final isMarkToken = highlightSajdaAndPauseMarks &&
          pauseMarkRegex.hasMatch(word) &&
          normalizedWord.length <= 1;

      if (isWordHighlighted || isMarkToken) {
        flushPlain();
        spans.add(
          TextSpan(
            text: word,
            recognizer: recognizer,
            style: effectiveBase.copyWith(
              color: highlightColor,
              fontWeight: isWordHighlighted ? FontWeight.bold : null,
            ),
          ),
        );
      } else {
        plainBuffer.write(word);
      }

      if (i < words.length - 1) {
        plainBuffer.write(' ');
      }
    }
    flushPlain();
    return spans;
  }
}

/// Renders a continuous RTL Mushaf text block for a contiguous list of [verses]
/// belonging to the same surah on a Mushaf page, with inline ornate verse-number
/// medallions (`MushafVerseMarker`) and tap-to-play verse support.
class MushafContinuousTextBlock extends StatefulWidget {
  final List<Verse> verses;
  final double fontSize;
  final bool useUthmanicScript;
  final Color textColor;
  final Color highlightColor;
  final bool isDark;
  final int activeVerseNumber;
  final int activeSurahNumber;
  final int? playingVerseNumber;
  final Set<int> bookmarkedVerseNumbers;
  final Set<String> highlightedWords;
  final bool highlightPauseMarks;
  final ValueChanged<Verse>? onVerseTap;
  final ValueChanged<Verse>? onVerseMarkerTap;

  const MushafContinuousTextBlock({
    super.key,
    required this.verses,
    required this.fontSize,
    required this.useUthmanicScript,
    required this.textColor,
    this.highlightColor = const Color(0xFFC62828),
    this.isDark = false,
    required this.activeVerseNumber,
    required this.activeSurahNumber,
    this.playingVerseNumber,
    this.bookmarkedVerseNumbers = const {},
    this.highlightedWords = const {},
    this.highlightPauseMarks = true,
    this.onVerseTap,
    this.onVerseMarkerTap,
  });

  @override
  State<MushafContinuousTextBlock> createState() =>
      _MushafContinuousTextBlockState();
}

class _MushafContinuousTextBlockState extends State<MushafContinuousTextBlock> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _rebuildRecognizers();
  }

  @override
  void didUpdateWidget(covariant MushafContinuousTextBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.verses != widget.verses ||
        oldWidget.onVerseTap != widget.onVerseTap) {
      _rebuildRecognizers();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  void _rebuildRecognizers() {
    _disposeRecognizers();
    if (widget.onVerseTap == null) return;
    for (final verse in widget.verses) {
      final recognizer = TapGestureRecognizer()
        ..onTap = () => widget.onVerseTap?.call(verse);
      _recognizers.add(recognizer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final normalizedHighlights = {
      ...MushafTextHelper.defaultDivineHighlightWords,
      ...widget.highlightedWords.map(QuranDataService.normalizeArabic),
    }.where((w) => w.isNotEmpty).toSet();

    final baseStyle = TextStyle(
      fontFamily: 'Amiri',
      fontSize: widget.fontSize,
      height: 2.1,
      color: widget.textColor,
      wordSpacing: 1.5,
    );

    final children = <InlineSpan>[];

    for (var i = 0; i < widget.verses.length; i++) {
      final verse = widget.verses[i];
      final displayText = MushafTextHelper.formatVerseDisplayText(
        verse,
        useUthmanicScript: widget.useUthmanicScript,
      );
      final isSelected = verse.surahNumber == widget.activeSurahNumber &&
          verse.numberInSurah == widget.activeVerseNumber;
      final isPlaying = widget.playingVerseNumber != null &&
          verse.numberInSurah == widget.playingVerseNumber;
      final isBookmarked =
          widget.bookmarkedVerseNumbers.contains(verse.numberInSurah);
      final recognizer =
          i < _recognizers.length ? _recognizers[i] : null;

      children.addAll(
        MushafTextHelper.buildHighlightedVerseSpans(
          verseText: displayText,
          baseStyle: baseStyle,
          highlightColor: widget.highlightColor,
          normalizedHighlightWords: normalizedHighlights,
          highlightSajdaAndPauseMarks: widget.highlightPauseMarks,
          isSelectedVerse: isSelected,
          isPlayingVerse: isPlaying,
          recognizer: recognizer,
        ),
      );

      children.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: MushafVerseMarker(
            verseNumber: verse.numberInSurah,
            fontSize: widget.fontSize,
            isBookmarked: isBookmarked,
            isSelected: isSelected,
            isPlaying: isPlaying,
            isDark: widget.isDark,
            onTap: widget.onVerseMarkerTap != null
                ? () => widget.onVerseMarkerTap!(verse)
                : widget.onVerseTap != null
                    ? () => widget.onVerseTap!(verse)
                    : null,
          ),
        ),
      );

      if (i < widget.verses.length - 1) {
        children.add(TextSpan(text: ' ', style: baseStyle));
      }
    }

    return Text.rich(
      TextSpan(children: children),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.justify,
    );
  }
}
