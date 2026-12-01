/// Represents a single Quranic verse (Ayah) with both Uthmanic and plain text
/// along with Mushaf page and Juz metadata.
class Verse {
  final int number;
  final int surahNumber;
  final int numberInSurah;
  final String textUthmani;
  final String textPlain;
  final int juz;
  final int page;
  final int manzil;
  final int ruku;
  final int hizbQuarter;
  final bool sajda;

  const Verse({
    required this.number,
    required this.surahNumber,
    required this.numberInSurah,
    required this.textUthmani,
    required this.textPlain,
    required this.juz,
    required this.page,
    this.manzil = 1,
    this.ruku = 1,
    this.hizbQuarter = 1,
    this.sajda = false,
  });

  /// Returns either Uthmanic or plain Arabic text.
  String getText({bool uthmani = true}) => uthmani ? textUthmani : textPlain;

  factory Verse.fromJson(
    Map<String, dynamic> json, {
    required int surahNumber,
  }) {
    final uthmani = (json['textUthmani'] as String?) ??
        (json['text'] as String?) ??
        '';
    final plain = (json['textPlain'] as String?) ?? uthmani;

    return Verse(
      number: (json['number'] as num?)?.toInt() ?? 0,
      surahNumber: (json['surahNumber'] as num?)?.toInt() ?? surahNumber,
      numberInSurah: (json['numberInSurah'] as num?)?.toInt() ?? 1,
      textUthmani: uthmani,
      textPlain: plain,
      juz: (json['juz'] as num?)?.toInt() ?? 1,
      page: (json['page'] as num?)?.toInt() ?? 1,
      manzil: (json['manzil'] as num?)?.toInt() ?? 1,
      ruku: (json['ruku'] as num?)?.toInt() ?? 1,
      hizbQuarter: (json['hizbQuarter'] as num?)?.toInt() ?? 1,
      sajda: json['sajda'] == true || json['sajda'] is Map,
    );
  }

  Map<String, dynamic> toJson() => {
        'number': number,
        'surahNumber': surahNumber,
        'numberInSurah': numberInSurah,
        'textUthmani': textUthmani,
        'textPlain': textPlain,
        'juz': juz,
        'page': page,
        'manzil': manzil,
        'ruku': ruku,
        'hizbQuarter': hizbQuarter,
        if (sajda) 'sajda': true,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Verse &&
          runtimeType == other.runtimeType &&
          surahNumber == other.surahNumber &&
          numberInSurah == other.numberInSurah;

  @override
  int get hashCode => Object.hash(surahNumber, numberInSurah);
}
