import 'quran_line.dart';

class QuranPageData {
  final int pageNumber;
  final int juzNumber;
  final List<QuranLine> lines;

  const QuranPageData({
    required this.pageNumber,
    required this.juzNumber,
    required this.lines,
  });

  factory QuranPageData.fromJson(Map<String, dynamic> json, {int fallbackPage = 1}) {
    final pageNum = (json['page'] as num?)?.toInt() ??
        (json['pageNumber'] as num?)?.toInt() ??
        fallbackPage;
    final juzNum = (json['juz'] as num?)?.toInt() ??
        (json['juzNumber'] as num?)?.toInt() ??
        1;
    final rawLines = json['lines'] as List<dynamic>? ?? const [];
    final parsedLines = rawLines
        .whereType<Map<String, dynamic>>()
        .map(QuranLine.fromJson)
        .toList(growable: false);

    return QuranPageData(
      pageNumber: pageNum,
      juzNumber: juzNum,
      lines: parsedLines,
    );
  }

  Map<String, dynamic> toJson() => {
        'page': pageNumber,
        'juz': juzNumber,
        'lines': lines.map((l) => l.toJson()).toList(growable: false),
      };
}
