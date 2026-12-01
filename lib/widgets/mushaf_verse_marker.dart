import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/surah.dart';
import '../theme/quran_theme.dart';

/// Converts western digits in [number] to Arabic-Indic digits (٠١٢٣٤٥٦٧٨٩).
String toArabicIndicDigits(int number) {
  const western = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  const arabicIndic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  var result = number.toString();
  for (var i = 0; i < western.length; i++) {
    result = result.replaceAll(western[i], arabicIndic[i]);
  }
  return result;
}

/// Ornate inline Medina Mushaf verse-number medallion (e.g., ٩٨, ٩٩, ١٠٠)
/// designed to sit inline with Uthmanic text via [WidgetSpan].
class MushafVerseMarker extends StatelessWidget {
  final int verseNumber;
  final double fontSize;
  final bool isBookmarked;
  final bool isSelected;
  final bool isPlaying;
  final bool isDark;
  final VoidCallback? onTap;

  const MushafVerseMarker({
    super.key,
    required this.verseNumber,
    required this.fontSize,
    this.isBookmarked = false,
    this.isSelected = false,
    this.isPlaying = false,
    this.isDark = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final arabicDigits = toArabicIndicDigits(verseNumber);
    final digitCount = arabicDigits.length;
    final diameter = fontSize * (digitCount >= 3 ? 1.48 : 1.34);

    final Color ringColor;
    final Color fillColor;
    final Color innerCircleColor;
    final Color dotColor;
    final Color textColor;

    if (isPlaying) {
      ringColor = QuranTheme.secondaryGold;
      fillColor = QuranTheme.primaryEmerald;
      innerCircleColor = QuranTheme.primaryEmerald;
      dotColor = QuranTheme.secondaryGold;
      textColor = Colors.white;
    } else if (isBookmarked) {
      ringColor = QuranTheme.secondaryGold;
      fillColor = QuranTheme.mushafCrimson;
      innerCircleColor = QuranTheme.mushafCrimson;
      dotColor = QuranTheme.secondaryGold;
      textColor = Colors.white;
    } else if (isSelected) {
      ringColor = QuranTheme.primaryEmerald;
      fillColor = QuranTheme.primaryEmerald.withValues(alpha: 0.15);
      innerCircleColor = isDark
          ? QuranTheme.mushafDarkPaper
          : QuranTheme.mushafPaperBackground;
      dotColor = QuranTheme.primaryEmerald;
      textColor = QuranTheme.primaryEmerald;
    } else {
      ringColor = isDark
          ? QuranTheme.warmGold
          : const Color(0xFF9E7738); // Warm Medina gold
      fillColor = isDark
          ? const Color(0xFF2E241A)
          : const Color(0xFF4A3423); // Dark umber rosette background
      innerCircleColor = isDark
          ? QuranTheme.mushafDarkPaper
          : const Color(0xFFFAF4E8); // Cream parchment inner medallion
      dotColor = isDark ? QuranTheme.warmGold : const Color(0xFFC5A059);
      textColor = isDark ? QuranTheme.mushafDarkInk : const Color(0xFF1E1E1E);
    }

    final badge = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: CustomPaint(
          painter: _VerseRosettePainter(
            ringColor: ringColor,
            fillColor: fillColor,
            innerCircleColor: innerCircleColor,
            dotColor: dotColor,
            isDark: isDark,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 1.0),
              child: Text(
                arabicDigits,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: fontSize * (digitCount >= 3 ? 0.44 : 0.52),
                  fontWeight: FontWeight.bold,
                  height: 1.0,
                  color: textColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (onTap == null) return badge;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: badge,
    );
  }
}

class _VerseRosettePainter extends CustomPainter {
  final Color ringColor;
  final Color fillColor;
  final Color innerCircleColor;
  final Color dotColor;
  final bool isDark;

  const _VerseRosettePainter({
    required this.ringColor,
    required this.fillColor,
    required this.innerCircleColor,
    required this.dotColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2 - 1.2;
    final innerRadius = outerRadius * 0.72;

    // 1. Draw outer 8-lobed scalloped rosette background & fill
    final rosettePath = Path();
    const lobes = 8;
    const steps = lobes * 4;
    for (var i = 0; i <= steps; i++) {
      final angle = (i / steps) * 2 * math.pi - math.pi / 2;
      final wave = (math.cos(i / steps * lobes * 2 * math.pi) + 1) * 0.5;
      final r = outerRadius * (0.84 + 0.16 * wave);
      final point = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        rosettePath.moveTo(point.dx, point.dy);
      } else {
        rosettePath.lineTo(point.dx, point.dy);
      }
    }
    rosettePath.close();

    // Fill rosette background
    canvas.drawPath(
      rosettePath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    // Draw outer stroke ring
    canvas.drawPath(
      rosettePath,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // 2. Draw 8 petal tip decorative dots
    final dotPaint = Paint()
      ..color = dotColor
      ..style = PaintingStyle.fill;
    final dotRadius = outerRadius * 0.075;

    for (var i = 0; i < lobes; i++) {
      final angle = (i / lobes) * 2 * math.pi - math.pi / 2;
      final dotPos = Offset(
        center.dx + outerRadius * 0.98 * math.cos(angle),
        center.dy + outerRadius * 0.98 * math.sin(angle),
      );
      canvas.drawCircle(dotPos, dotRadius, dotPaint);
    }

    // 3. Draw inner medallion circle fill & gold border
    canvas.drawCircle(
      center,
      innerRadius,
      Paint()
        ..color = innerCircleColor
        ..style = PaintingStyle.fill,
    );

    canvas.drawCircle(
      center,
      innerRadius,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    canvas.drawCircle(
      center,
      innerRadius * 0.88,
      Paint()
        ..color = ringColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
  }

  @override
  bool shouldRepaint(covariant _VerseRosettePainter oldDelegate) =>
      oldDelegate.ringColor != ringColor ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.innerCircleColor != innerCircleColor ||
      oldDelegate.dotColor != dotColor ||
      oldDelegate.isDark != isDark;
}

/// Ornamental Surah header banner modeled after traditional printed Mushaf pages.
class MushafSurahHeader extends StatelessWidget {
  final Surah surah;
  final double fontSize;
  final bool isDark;

  const MushafSurahHeader({
    super.key,
    required this.surah,
    required this.fontSize,
    this.isDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isDark
        ? QuranTheme.warmGold.withValues(alpha: 0.65)
        : const Color(0xFFB58D44);
    final bannerFill = isDark
        ? const Color(0xFF1F2620)
        : const Color(0xFFF3EBD8);
    final titleColor = isDark ? QuranTheme.mushafDarkInk : QuranTheme.mushafInk;
    final metaColor = isDark
        ? QuranTheme.warmGold.withValues(alpha: 0.85)
        : const Color(0xFF6B532C);

    final surahTitle = surah.nameUthmani.isNotEmpty
        ? surah.nameUthmani
        : 'سُورَةُ ${surah.nameArabic}';

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: bannerFill,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor, width: 1.4),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: borderColor.withValues(alpha: 0.14),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: borderColor.withValues(alpha: 0.55),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Text(
                    surah.revelationType,
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: metaColor,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      surahTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: (fontSize * 0.88).clamp(17.0, 26.0),
                        fontWeight: FontWeight.bold,
                        color: titleColor,
                      ),
                    ),
                  ),
                  Text(
                    '${toArabicIndicDigits(surah.verseCount)} آية',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: metaColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (surah.hasBismillahHeader)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Text(
                'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: (fontSize * 0.96).clamp(18.0, 32.0),
                  fontWeight: FontWeight.bold,
                  color: titleColor,
                  height: 1.7,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
