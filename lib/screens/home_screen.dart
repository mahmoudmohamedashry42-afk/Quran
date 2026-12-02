import 'package:flutter/material.dart';
import '../models/juz.dart';
import '../models/surah.dart';
import '../models/verse.dart';
import '../services/local_audio_path_service.dart';
import '../services/quran_audio_controller.dart';
import '../services/quran_data_service.dart';
import '../services/reading_preferences_service.dart';
import '../widgets/app_logo.dart';
import 'bookmarks_screen.dart';

class HomeScreen extends StatefulWidget {
  final void Function(Surah surah, {int? verseNumber, int? pageNumber})
      onSurahClick;
  final Function(Surah) onPlayAudioClick;
  final VoidCallback onNavigateBookmarks;

  const HomeScreen({
    super.key,
    required this.onSurahClick,
    required this.onPlayAudioClick,
    required this.onNavigateBookmarks,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedTab = 0; // 0: Surahs, 1: Juz, 2: Bookmarks
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quranService = QuranDataService.instance;
    final prefsService = ReadingPreferencesService.instance;
    final audioPathService = LocalAudioPathService.instance;
    final audioController = QuranAudioController.instance;
    final trimmedQuery = _searchQuery.trim();
    final isSearching = trimmedQuery.isNotEmpty;

    final filteredSurahs = quranService.searchSurahs(trimmedQuery);
    final matchingVerses = isSearching
        ? quranService.searchVerses(trimmedQuery, limit: 40)
        : const <Verse>[];
    final juzList = quranService.juzs;

    return ListenableBuilder(
      listenable: Listenable.merge([
        prefsService,
        audioPathService,
        audioController,
      ]),
      builder: (context, _) {
        final lastRead = prefsService.lastReadPosition;
        final continueSurah =
            quranService.getSurahByNumber(lastRead.surahNumber) ??
                quranService.surahs.first;

        return Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Header (clean Islamic emblem + app title + search bar)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const AppLogo(size: 36),
                          const SizedBox(width: 6),
                          Text(
                            "القرآن الكريم",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          IconButton(
                            tooltip: theme.brightness == Brightness.dark ? 'الوضع الفاتح' : 'الوضع الليلي',
                            icon: Icon(
                              theme.brightness == Brightness.dark ? Icons.light_mode : Icons.dark_mode,
                              size: 20,
                              color: theme.colorScheme.secondary,
                            ),
                            onPressed: () {
                              final nextMode = theme.brightness == Brightness.dark ? 'light' : 'dark';
                              ReadingPreferencesService.instance.setThemeMode(nextMode);
                            },
                          ),
                          IconButton(
                            tooltip: 'تحميل التلاوة بدون إنترنت',
                            icon: Icon(
                              Icons.download_rounded,
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                            onPressed: () => _showBatchDownloadDialog(context),
                          ),
                        ],
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (value) =>
                                setState(() => _searchQuery = value),
                            decoration: InputDecoration(
                              hintText: "ابحث في السور أو الآيات...",
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: isSearching
                                  ? IconButton(
                                      icon: const Icon(Icons.close, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = "");
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: theme.colorScheme.surface,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 0,
                                horizontal: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(26),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Continue Reading Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "متابعة القراءة",
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "سورة ${continueSurah.nameArabic} - آية ${lastRead.verseNumber} • صفحة ${lastRead.pageNumber}",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () => widget.onSurahClick(
                            continueSurah,
                            verseNumber: lastRead.verseNumber,
                            pageNumber: lastRead.pageNumber,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.secondary,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text("تابع القراءة"),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Segmented Tabs (hidden while displaying combined search results)
                  if (!isSearching) ...[
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          _buildTabButton("السور", 0),
                          _buildTabButton("الأجزاء", 1),
                          _buildTabButton("العلامات", 2),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Content List / Search Results
                  Expanded(
                    child: isSearching
                        ? _buildSearchResults(
                            context,
                            theme,
                            quranService,
                            audioPathService,
                            audioController,
                            filteredSurahs,
                            matchingVerses,
                          )
                        : _selectedTab == 0
                            ? ListView.separated(
                                itemCount: filteredSurahs.length,
                                separatorBuilder: (context, index) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final surah = filteredSurahs[index];
                                  return _buildSurahItem(
                                    surah,
                                    theme,
                                    audioPathService,
                                    audioController,
                                  );
                                },
                              )
                            : _selectedTab == 2
                                ? Column(
                                    children: [
                                      if (prefsService.bookmarks.isNotEmpty)
                                        Align(
                                          alignment:
                                              AlignmentDirectional.centerEnd,
                                          child: TextButton.icon(
                                            onPressed:
                                                widget.onNavigateBookmarks,
                                            icon: const Icon(
                                              Icons.open_in_new,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              "عرض في صفحة مستقلة",
                                            ),
                                          ),
                                        ),
                                      Expanded(
                                        child: BookmarksScreen(
                                          bookmarks: prefsService.bookmarks,
                                          onBookmarkClick: (
                                            surah, {
                                            verseNumber,
                                            pageNumber,
                                          }) {
                                            widget.onSurahClick(
                                              surah,
                                              verseNumber: verseNumber,
                                              pageNumber: pageNumber,
                                            );
                                          },
                                          onRemoveBookmark: (bookmark) =>
                                              prefsService.removeBookmark(
                                            bookmark.id,
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : juzList.isEmpty
                                    ? Center(
                                        child: Text(
                                          "قائمة الأجزاء",
                                          style: TextStyle(
                                            color: theme.colorScheme.onSurface
                                                .withValues(alpha: 0.6),
                                          ),
                                        ),
                                      )
                                    : ListView.separated(
                                        itemCount: juzList.length,
                                        separatorBuilder: (context, index) =>
                                            const SizedBox(height: 8),
                                        itemBuilder: (context, index) {
                                          final juz = juzList[index];
                                          return _buildJuzItem(
                                            juz,
                                            theme,
                                            quranService,
                                          );
                                        },
                                      ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchResults(
    BuildContext context,
    ThemeData theme,
    QuranDataService quranService,
    LocalAudioPathService audioPathService,
    QuranAudioController audioController,
    List<Surah> matchingSurahs,
    List<Verse> matchingVerses,
  ) {
    if (matchingSurahs.isEmpty && matchingVerses.isEmpty) {
      return Center(
        child: Text(
          "لم يتم العثور على نتائج مطابقة",
          style: TextStyle(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            fontSize: 15,
          ),
        ),
      );
    }

    return ListView(
      children: [
        if (matchingSurahs.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              "السور (${matchingSurahs.length})",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          ...matchingSurahs.map(
            (surah) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildSurahItem(
                surah,
                theme,
                audioPathService,
                audioController,
              ),
            ),
          ),
        ],
        if (matchingVerses.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Text(
              "الآيات (${matchingVerses.length})",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          ...matchingVerses.map((verse) {
            final surah = quranService.getSurahByNumber(verse.surahNumber);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  title: Text(
                    verse.textUthmani,
                    style: const TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 18,
                      height: 1.8,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      "سورة ${surah?.nameArabic ?? verse.surahNumber} • آية ${verse.numberInSurah} • صفحة ${verse.page}",
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  onTap: surah == null
                      ? null
                      : () => widget.onSurahClick(
                            surah,
                            verseNumber: verse.numberInSurah,
                            pageNumber: verse.page,
                          ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildTabButton(String title, int index) {
    final isSelected = _selectedTab == index;
    final theme = Theme.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedTab = index);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? theme.colorScheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              color: isSelected ? Colors.white : theme.colorScheme.onSurface,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSurahItem(
    Surah surah,
    ThemeData theme,
    LocalAudioPathService audioPathService,
    QuranAudioController audioController,
  ) {
    final isDownloaded = audioPathService.isSurahDownloadedSync(surah.number);
    final isDownloadingThis = audioController.isDownloading &&
        audioController.currentSurah?.number == surah.number;

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: theme.colorScheme.secondary,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            surah.number.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        title: Text(
          surah.nameArabic,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: theme.colorScheme.onSurface,
          ),
        ),
        subtitle: Text(
          "${surah.revelationType} • ${surah.verseCount} آيات",
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Show download icon ONLY when the surah is NOT downloaded locally yet.
            if (isDownloadingThis)
              IconButton(
                tooltip: 'إلغاء التحميل',
                onPressed: audioController.cancelDownload,
                icon: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    value: audioController.downloadProgress,
                    strokeWidth: 2.2,
                    color: theme.colorScheme.primary,
                  ),
                ),
              )
            else if (!isDownloaded)
              IconButton(
                tooltip: 'تحميل السورة للاستماع بدون إنترنت',
                icon: Icon(
                  Icons.download_for_offline_outlined,
                  color: theme.colorScheme.secondary,
                ),
                onPressed: () async {
                  final ok = await audioController.downloadSurahOnly(surah);
                  if (!mounted) return;
                  if (!ok) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          audioController.errorMessage ??
                              'تعذر تحميل سورة ${surah.nameArabic}',
                        ),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 2),
                        content: Text(
                          'تم تحميل سورة ${surah.nameArabic} للتشغيل بدون إنترنت',
                        ),
                      ),
                    );
                  }
                },
              ),
            IconButton(
              icon: Icon(Icons.play_arrow, color: theme.colorScheme.primary),
              onPressed: () => widget.onPlayAudioClick(surah),
            ),
          ],
        ),
        onTap: () => widget.onSurahClick(
          surah,
          verseNumber: 1,
          pageNumber: surah.startPage,
        ),
      ),
    );
  }

  Widget _buildJuzItem(
    Juz juz,
    ThemeData theme,
    QuranDataService quranService,
  ) {
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            juz.number.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        title: Text(
          "الجزء ${juz.number}",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: theme.colorScheme.onSurface,
          ),
        ),
        subtitle: Text(
          "يبدأ من سورة ${juz.startSurah} (آية ${juz.startVerse}) • صفحة ${juz.startPage}",
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        onTap: () {
          final targetSurah =
              quranService.getSurahByNumber(juz.startSurahNumber);
          if (targetSurah != null) {
            widget.onSurahClick(
              targetSurah,
              verseNumber: juz.startVerse,
              pageNumber: juz.startPage,
            );
          }
        },
      ),
    );
  }

  void _showBatchDownloadDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تحميل التلاوة بدون إنترنت'),
        content: const Text(
          'هل تريد تحميل جميع سور القرآن الكريم (صوت الشيخ محمد صديق المنشاوي) للاستماع إليها بدون اتصال بالإنترنت؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _startBatchDownload(context);
            },
            child: const Text('بدء التحميل'),
          ),
        ],
      ),
    );
  }

  void _startBatchDownload(BuildContext context) {
    final allSurahs = QuranDataService.instance.surahs;
    final missingSurahs = allSurahs
        .where((s) => !LocalAudioPathService.instance.isSurahDownloadedSync(s.number))
        .map((s) => s.number)
        .toList();

    if (missingSurahs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('جميع السور مُحملة مسبقاً للاستماع بدون إنترنت!')),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          int completed = 0;
          String currentName = '';
          bool isDownloading = true;

          QuranAudioController.instance.downloadSurahsBatch(
            missingSurahs,
            onProgress: (c, t, name) {
              if (dialogContext.mounted) {
                setDialogState(() {
                  completed = c;
                  currentName = name;
                  if (c >= t) isDownloading = false;
                });
              }
            },
          ).catchError((_) {
            if (dialogContext.mounted) {
              setDialogState(() => isDownloading = false);
            }
          });

          return AlertDialog(
            title: const Text('جاري تحميل التلاوة...'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: missingSurahs.isNotEmpty ? completed / missingSurahs.length : 0),
                const SizedBox(height: 16),
                Text('جاري تحميل: سورة $currentName'),
                const SizedBox(height: 8),
                Text('المكتمل: $completed من ${missingSurahs.length}'),
              ],
            ),
            actions: [
              if (!isDownloading)
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('إغلاق'),
                ),
            ],
          );
        },
      ),
    );
  }
}
