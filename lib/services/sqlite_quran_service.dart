import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/bookmark.dart';
import '../models/reading_position.dart';
import '../models/surah.dart';
import '../models/verse.dart';
import '../models/verse_timing.dart';

/// Local SQLite database loader (`assets/data/quran.db` via `sqflite`)
/// managing high-performance offline Quran text, surahs, juzs, search, bookmarks,
/// last-read position, and Sheikh Al-Minshawi verse timestamps (`start_ms` / `end_ms`).
class SqliteQuranService {
  SqliteQuranService._();

  static final SqliteQuranService instance = SqliteQuranService._();

  static const String dbAssetPath = 'assets/data/quran.db';

  Database? _db;
  bool _isInitialized = false;
  String? _errorMessage;

  bool get isInitialized => _isInitialized;
  String? get errorMessage => _errorMessage;

  Future<void> init() async {
    if (_isInitialized && _db != null) return;

    try {
      final databasesPath = await getDatabasesPath();
      final localDbPath = join(databasesPath, 'quran.db');

      final exists = await databaseExists(localDbPath);
      if (!exists) {
        try {
          final data = await rootBundle.load(dbAssetPath);
          final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
          await File(localDbPath).writeAsBytes(bytes, flush: true);
        } catch (_) {
          // Fallback to onCreate seeding
        }
      }

      _db = await openDatabase(
        localDbPath,
        version: 1,
        onCreate: (db, version) async {
          await _createTables(db);
          await _seedDatabaseFromAssets(db);
        },
      );

      final countResult = await _db!.rawQuery("SELECT COUNT(*) as cnt FROM sqlite_master WHERE type='table' AND name='surahs'");
      final hasTable = (Sqflite.firstIntValue(countResult) ?? 0) > 0;
      if (!hasTable) {
        await _createTables(_db!);
        await _seedDatabaseFromAssets(_db!);
      } else {
        final countSurahs = Sqflite.firstIntValue(await _db!.rawQuery('SELECT COUNT(*) FROM surahs')) ?? 0;
        if (countSurahs == 0) {
          await _seedDatabaseFromAssets(_db!);
        }
      }

      _isInitialized = true;
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'تعذر تحميل قاعدة بيانات القرآن المحلية، يرجى التحقق من توفر البيانات: $e';
      if (kDebugMode) {
        print(_errorMessage);
      }
      _isInitialized = false;
    }
  }

  Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS surahs (
        number INTEGER PRIMARY KEY,
        name_arabic TEXT,
        name_uthmani TEXT,
        name_english TEXT,
        english_translation TEXT,
        revelation_type TEXT,
        verse_count INTEGER,
        juz_numbers TEXT,
        pages TEXT,
        audio_url TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS verses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        surah_number INTEGER,
        number_in_surah INTEGER,
        page INTEGER,
        juz INTEGER,
        text_simple TEXT,
        text_uthmani TEXT,
        start_ms INTEGER,
        end_ms INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS verse_timings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        surah_number INTEGER,
        verse_number INTEGER,
        start_ms INTEGER,
        end_ms INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS bookmarks (
        id TEXT PRIMARY KEY,
        surah_number INTEGER,
        surah_name TEXT,
        verse_number INTEGER,
        page_number INTEGER,
        timestamp INTEGER,
        note TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS last_read (
        id INTEGER PRIMARY KEY DEFAULT 1,
        surah_number INTEGER,
        verse_number INTEGER,
        page_number INTEGER,
        updated_at INTEGER
      )
    ''');

    await db.execute('CREATE INDEX IF NOT EXISTS idx_verses_surah ON verses(surah_number)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_verses_page ON verses(page)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_verses_juz ON verses(juz)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_timings_verse ON verse_timings(surah_number, verse_number)');
  }

  Future<void> _seedDatabaseFromAssets(Database db) async {
    try {
      final jsonString = await rootBundle.loadString('assets/data/quran_data.json');
      final decoded = json.decode(jsonString) as Map<String, dynamic>;
      final rawSurahs = decoded['surahs'] as List<dynamic>? ?? [];

      Map<String, Map<String, int>> timingsMap = {};
      try {
        final timingsString = await rootBundle.loadString('assets/data/verse_timings.json');
        final timingsDecoded = json.decode(timingsString);
        if (timingsDecoded is Map) {
          timingsDecoded.forEach((key, val) {
            if (val is Map) {
              timingsMap[key.toString()] = {
                'start_ms': (val['start_ms'] as num?)?.toInt() ?? 0,
                'end_ms': (val['end_ms'] as num?)?.toInt() ?? 0,
              };
            }
          });
        }
      } catch (_) {}

      await db.transaction((txn) async {
        for (final rawSurah in rawSurahs) {
          if (rawSurah is! Map<String, dynamic>) continue;
          final surah = Surah.fromJson(rawSurah);

          await txn.insert(
            'surahs',
            {
              'number': surah.number,
              'name_arabic': surah.nameArabic,
              'name_uthmani': surah.nameUthmani,
              'name_english': surah.nameEnglish,
              'english_translation': surah.englishTranslation,
              'revelation_type': surah.revelationType,
              'verse_count': surah.verseCount,
              'juz_numbers': json.encode(surah.juzNumbers),
              'pages': json.encode(surah.pages),
              'audio_url': surah.audioUrl,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );

          for (final verse in surah.verses) {
            final timingKey = '${verse.surahNumber}_${verse.numberInSurah}';
            final timing = timingsMap[timingKey];
            final startMs = timing?['start_ms'] ?? 0;
            final endMs = timing?['end_ms'] ?? 0;

            await txn.insert(
              'verses',
              {
                'surah_number': verse.surahNumber,
                'number_in_surah': verse.numberInSurah,
                'page': verse.page,
                'juz': verse.juz,
                'text_simple': verse.textPlain,
                'text_uthmani': verse.textUthmani,
                'start_ms': startMs,
                'end_ms': endMs,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );

            if (startMs > 0 || endMs > 0) {
              await txn.insert(
                'verse_timings',
                {
                  'surah_number': verse.surahNumber,
                  'verse_number': verse.numberInSurah,
                  'start_ms': startMs,
                  'end_ms': endMs,
                },
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }
        }
      });
    } catch (e) {
      if (kDebugMode) {
        print('Error seeding SQLite database: $e');
      }
    }
  }

  Future<List<Surah>> getSurahs() async {
    await init();
    if (_db == null) return [];

    final surahRows = await _db!.query('surahs', orderBy: 'number ASC');
    final List<Surah> surahs = [];

    int globalVerseNum = 1;
    for (final row in surahRows) {
      final surahNum = row['number'] as int;
      final verseRows = await _db!.query(
        'verses',
        where: 'surah_number = ?',
        whereArgs: [surahNum],
        orderBy: 'number_in_surah ASC',
      );

      final verses = verseRows.map((vRow) {
        final v = Verse(
          number: globalVerseNum++,
          surahNumber: vRow['surah_number'] as int,
          numberInSurah: vRow['number_in_surah'] as int,
          page: vRow['page'] as int,
          juz: vRow['juz'] as int,
          textPlain: vRow['text_simple'] as String? ?? '',
          textUthmani: vRow['text_uthmani'] as String? ?? '',
        );
        return v;
      }).toList(growable: false);

      final juzNumsList = _parseIntList(row['juz_numbers']);
      final pagesList = _parseIntList(row['pages']);

      surahs.add(
        Surah(
          number: surahNum,
          nameArabic: row['name_arabic'] as String? ?? '',
          nameUthmani: row['name_uthmani'] as String? ?? '',
          nameEnglish: row['name_english'] as String? ?? '',
          englishTranslation: row['english_translation'] as String? ?? '',
          revelationType: row['revelation_type'] as String? ?? 'مكية',
          verseCount: row['verse_count'] as int? ?? verses.length,
          juzNumbers: juzNumsList.isNotEmpty ? juzNumsList : [1],
          pages: pagesList.isNotEmpty ? pagesList : [1],
          audioUrl: row['audio_url'] as String?,
          verses: verses,
        ),
      );
    }

    return surahs;
  }

  Future<List<Verse>> getVersesByPage(int pageNumber) async {
    await init();
    if (_db == null) return [];

    final rows = await _db!.query(
      'verses',
      where: 'page = ?',
      whereArgs: [pageNumber],
      orderBy: 'surah_number ASC, number_in_surah ASC',
    );

    return rows.map((vRow) {
      return Verse(
        number: vRow['id'] as int? ?? 0,
        surahNumber: vRow['surah_number'] as int,
        numberInSurah: vRow['number_in_surah'] as int,
        page: vRow['page'] as int,
        juz: vRow['juz'] as int,
        textPlain: vRow['text_simple'] as String? ?? '',
        textUthmani: vRow['text_uthmani'] as String? ?? '',
      );
    }).toList(growable: false);
  }

  Future<List<Verse>> getVersesForSurah(int surahNumber) async {
    await init();
    if (_db == null) return [];

    final rows = await _db!.query(
      'verses',
      where: 'surah_number = ?',
      whereArgs: [surahNumber],
      orderBy: 'number_in_surah ASC',
    );

    return rows.map((vRow) {
      return Verse(
        number: vRow['id'] as int? ?? 0,
        surahNumber: vRow['surah_number'] as int,
        numberInSurah: vRow['number_in_surah'] as int,
        page: vRow['page'] as int,
        juz: vRow['juz'] as int,
        textPlain: vRow['text_simple'] as String? ?? '',
        textUthmani: vRow['text_uthmani'] as String? ?? '',
      );
    }).toList(growable: false);
  }

  Future<VerseTiming?> getVerseTiming(int surahNumber, int verseNumber) async {
    await init();
    if (_db == null) return null;

    final rows = await _db!.query(
      'verses',
      where: 'surah_number = ? AND number_in_surah = ?',
      whereArgs: [surahNumber, verseNumber],
      limit: 1,
    );

    if (rows.isEmpty) return null;
    final row = rows.first;
    final startMs = row['start_ms'] as int? ?? 0;
    final endMs = row['end_ms'] as int? ?? 0;
    if (startMs == 0 && endMs == 0) return null;

    return VerseTiming(
      verseNumber: verseNumber,
      startMs: startMs,
      endMs: endMs,
    );
  }

  Future<List<Verse>> searchVerses(String query, {int limit = 50}) async {
    await init();
    if (_db == null || query.trim().isEmpty) return [];

    final cleanQuery = '%${query.trim()}%';
    final rows = await _db!.query(
      'verses',
      where: 'text_simple LIKE ? OR text_uthmani LIKE ?',
      whereArgs: [cleanQuery, cleanQuery],
      limit: limit,
    );

    return rows.map((vRow) {
      return Verse(
        number: vRow['id'] as int? ?? 0,
        surahNumber: vRow['surah_number'] as int,
        numberInSurah: vRow['number_in_surah'] as int,
        page: vRow['page'] as int,
        juz: vRow['juz'] as int,
        textPlain: vRow['text_simple'] as String? ?? '',
        textUthmani: vRow['text_uthmani'] as String? ?? '',
      );
    }).toList(growable: false);
  }

  Future<List<QuranBookmark>> getBookmarks() async {
    await init();
    if (_db == null) return [];

    final rows = await _db!.query('bookmarks', orderBy: 'timestamp DESC');
    return rows.map((r) {
      return QuranBookmark(
        id: r['id'] as String,
        surahNumber: r['surah_number'] as int,
        surahNameArabic: r['surah_name'] as String? ?? '',
        verseNumber: r['verse_number'] as int?,
        pageNumber: r['page_number'] as int? ?? 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int? ?? 0),
        verseSnippet: r['note'] as String?,
      );
    }).toList();
  }

  Future<void> saveBookmark(QuranBookmark bookmark) async {
    await init();
    if (_db == null) return;

    await _db!.insert(
      'bookmarks',
      {
        'id': bookmark.id,
        'surah_number': bookmark.surahNumber,
        'surah_name': bookmark.surahNameArabic,
        'verse_number': bookmark.verseNumber,
        'page_number': bookmark.pageNumber,
        'timestamp': bookmark.createdAt.millisecondsSinceEpoch,
        'note': bookmark.verseSnippet,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeBookmark(String id) async {
    await init();
    if (_db == null) return;

    await _db!.delete(
      'bookmarks',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<ReadingPosition?> getLastRead() async {
    await init();
    if (_db == null) return null;

    final rows = await _db!.query('last_read', where: 'id = 1', limit: 1);
    if (rows.isEmpty) return null;

    final row = rows.first;
    return ReadingPosition(
      surahNumber: row['surah_number'] as int? ?? 1,
      verseNumber: row['verse_number'] as int? ?? 1,
      pageNumber: row['page_number'] as int? ?? 1,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int? ?? 0),
    );
  }

  Future<void> saveLastRead(ReadingPosition position) async {
    await init();
    if (_db == null) return;

    await _db!.insert(
      'last_read',
      {
        'id': 1,
        'surah_number': position.surahNumber,
        'verse_number': position.verseNumber,
        'page_number': position.pageNumber,
        'updated_at': position.updatedAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  List<int> _parseIntList(dynamic raw) {
    if (raw is String) {
      try {
        final decoded = json.decode(raw);
        if (decoded is List) {
          return decoded.whereType<num>().map((e) => e.toInt()).toList();
        }
      } catch (_) {}
    }
    return [1];
  }
}
