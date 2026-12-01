import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../theme/quran_theme.dart';
import '../services/pdf_mushaf_service.dart';

/// Widget responsible for rendering authentic Mushaf pages directly from
/// [Holy-Quran-Mushaf.pdf] with full vertical scrollability.
class MushafPageViewWidget extends StatelessWidget {
  final int pageNumber;
  final double fontSize;
  final bool isDark;
  final int? playingVerseNumber;
  final ValueChanged<int>? onVerseTap;
  final Widget? fallbackWidget;

  const MushafPageViewWidget({
    super.key,
    required this.pageNumber,
    required this.fontSize,
    required this.isDark,
    this.playingVerseNumber,
    this.onVerseTap,
    this.fallbackWidget,
  });

  @override
  Widget build(BuildContext context) {
    final paperColor = isDark
        ? QuranTheme.mushafDarkPaper
        : QuranTheme.mushafPaperBackground;

    return FutureBuilder<Uint8List?>(
      future: PdfMushafService.instance.renderPageImage(pageNumber),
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

        final imageBytes = snapshot.data;
        if (imageBytes == null) {
          if (fallbackWidget != null) {
            return fallbackWidget!;
          }
          return Container(
            color: paperColor,
            alignment: Alignment.center,
            child: const Text(
              'تعذر عرض صفحة المصحف من ملف PDF',
              style: TextStyle(fontFamily: 'Amiri'),
            ),
          );
        }

        Widget pdfImageWidget = Image.memory(
          imageBytes,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        );

        if (isDark) {
          pdfImageWidget = ColorFiltered(
            colorFilter: const ColorFilter.matrix([
              -0.9, 0, 0, 0, 240,
              0, -0.9, 0, 0, 240,
              0, 0, -0.9, 0, 240,
              0, 0, 0, 1, 0,
            ]),
            child: pdfImageWidget,
          );
        }

        return Container(
          color: paperColor,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Center(
              child: pdfImageWidget,
            ),
          ),
        );
      },
    );
  }
}
