import 'package:flutter/material.dart';
import '../models/quran_line.dart';
import '../../../widgets/mushaf_verse_marker.dart';
import '../../../theme/quran_theme.dart';

class MushafLineWidget extends StatelessWidget {
  final QuranLine line;
  final double fontSize;
  final Color textColor;
  final bool isDark;
  final int? playingVerseNumber;
  final ValueChanged<int>? onVerseTap;

  const MushafLineWidget({
    super.key,
    required this.line,
    required this.fontSize,
    required this.textColor,
    required this.isDark,
    this.playingVerseNumber,
    this.onVerseTap,
  });

  @override
  Widget build(BuildContext context) {
    if (line.lineType == 'surah-header') {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1F2620) : const Color(0xFFF3EBD8),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDark ? QuranTheme.warmGold.withValues(alpha: 0.6) : const Color(0xFFB58D44),
            width: 1.2,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          line.words.isNotEmpty ? line.words.first.text : 'سورة',
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: fontSize * 0.9,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      );
    }

    if (line.lineType == 'basmala') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: fontSize * 0.95,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Wrap(
        textDirection: TextDirection.rtl,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 2,
        children: [
          for (final word in line.words) ...[
            Text(
              word.text,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: fontSize,
                height: 1.85,
                color: textColor,
              ),
            ),
            if (word.ayahNumber != null && word.ayahNumber! > 0)
              MushafVerseMarker(
                verseNumber: word.ayahNumber!,
                fontSize: fontSize,
                isPlaying: playingVerseNumber == word.ayahNumber,
                isDark: isDark,
                onTap: word.ayahNumber != null
                    ? () => onVerseTap?.call(word.ayahNumber!)
                    : null,
              ),
          ],
        ],
      ),
    );
  }
}
