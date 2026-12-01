/// Represents the start and end timestamps (in milliseconds) of a single
/// verse inside a surah's audio recitation file.
class VerseTiming {
  final int verseNumber;
  final int startMs;
  final int endMs;

  const VerseTiming({
    required this.verseNumber,
    required this.startMs,
    required this.endMs,
  });

  Duration get startDuration => Duration(milliseconds: startMs);
  Duration get endDuration => Duration(milliseconds: endMs);
  Duration get duration =>
      Duration(milliseconds: endMs > startMs ? endMs - startMs : 0);

  bool containsMs(int positionMs) => positionMs >= startMs && positionMs < endMs;

  factory VerseTiming.fromJson(Map<String, dynamic> json) {
    final verse = (json['v'] as num?)?.toInt() ??
        (json['verseNumber'] as num?)?.toInt() ??
        (json['ayah'] as num?)?.toInt() ??
        1;
    final start = (json['s'] as num?)?.toInt() ??
        (json['startMs'] as num?)?.toInt() ??
        (json['start_time'] as num?)?.toInt() ??
        0;
    final end = (json['e'] as num?)?.toInt() ??
        (json['endMs'] as num?)?.toInt() ??
        (json['end_time'] as num?)?.toInt() ??
        start;
    return VerseTiming(
      verseNumber: verse,
      startMs: start < 0 ? 0 : start,
      endMs: end < start ? start : end,
    );
  }

  Map<String, dynamic> toJson() => {
        'v': verseNumber,
        's': startMs,
        'e': endMs,
      };
}
