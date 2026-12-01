/// Represents the user's persisted reading position in the Mushaf.
class ReadingPosition {
  final int surahNumber;
  final int verseNumber;
  final int pageNumber;
  final DateTime updatedAt;

  const ReadingPosition({
    required this.surahNumber,
    required this.verseNumber,
    required this.pageNumber,
    required this.updatedAt,
  });

  factory ReadingPosition.initial() => ReadingPosition(
        surahNumber: 1,
        verseNumber: 1,
        pageNumber: 1,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );

  ReadingPosition copyWith({
    int? surahNumber,
    int? verseNumber,
    int? pageNumber,
    DateTime? updatedAt,
  }) {
    return ReadingPosition(
      surahNumber: surahNumber ?? this.surahNumber,
      verseNumber: verseNumber ?? this.verseNumber,
      pageNumber: pageNumber ?? this.pageNumber,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory ReadingPosition.fromJson(Map<String, dynamic> json) {
    final surah = (json['surahNumber'] as num?)?.toInt() ?? 1;
    final verse = (json['verseNumber'] as num?)?.toInt() ?? 1;
    final page = (json['pageNumber'] as num?)?.toInt() ?? 1;
    final millis = (json['updatedAtMillis'] as num?)?.toInt() ?? 0;

    return ReadingPosition(
      surahNumber: surah.clamp(1, 114),
      verseNumber: verse < 1 ? 1 : verse,
      pageNumber: page.clamp(1, 604),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(millis),
    );
  }

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'verseNumber': verseNumber,
        'pageNumber': pageNumber,
        'updatedAtMillis': updatedAt.millisecondsSinceEpoch,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReadingPosition &&
          runtimeType == other.runtimeType &&
          surahNumber == other.surahNumber &&
          verseNumber == other.verseNumber &&
          pageNumber == other.pageNumber;

  @override
  int get hashCode => Object.hash(surahNumber, verseNumber, pageNumber);
}
