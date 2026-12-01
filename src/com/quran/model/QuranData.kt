package com.quran.model

import kotlin.collections.List
import kotlin.collections.listOf

data class Surah(
    val number: Int,
    val nameArabic: String,
    val nameEnglish: String,
    val revelationType: String, // "مكية" or "مدنية"
    val verseCount: Int,
    val juzNumber: Int
)

data class Juz(
    val number: Int,
    val startSurah: String,
    val startVerse: Int
)

object QuranRepository {
    val sampleSurahs: List<Surah> = listOf(
        Surah(1, "الفاتحة", "Al-Fatiha", "مكية", 7, 1),
        Surah(2, "البقرة", "Al-Baqarah", "مدنية", 286, 1),
        Surah(3, "آل عمران", "Ali 'Imran", "مدنية", 200, 3),
        Surah(4, "النساء", "An-Nisa", "مدنية", 176, 4),
        Surah(5, "المائدة", "Al-Ma'idah", "مدنية", 120, 6),
        Surah(6, "الأنعام", "Al-An'am", "مكية", 165, 7),
        Surah(7, "الأعراف", "Al-A'raf", "مكية", 206, 8),
        Surah(8, "الأنفال", "Al-Anfal", "مدنية", 75, 9),
        Surah(9, "التوبة", "At-Tawbah", "مدنية", 129, 10),
        Surah(10, "يونس", "Yunus", "مكية", 109, 11)
    )

    val sampleJuzs: List<Juz> = listOf(
        Juz(1, "الفاتحة", 1),
        Juz(2, "البقرة", 142),
        Juz(3, "البقرة", 253),
        Juz(4, "آل عمران", 93),
        Juz(5, "النساء", 24)
    )
}
