/// Represents one of the 30 Juz divisions of the Holy Quran.
class Juz {
  final int number;
  final String startSurah;
  final int startSurahNumber;
  final int startVerse;
  final int startPage;

  const Juz({
    required this.number,
    required this.startSurah,
    this.startSurahNumber = 1,
    required this.startVerse,
    this.startPage = 1,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Juz &&
          runtimeType == other.runtimeType &&
          number == other.number;

  @override
  int get hashCode => number.hashCode;
}
