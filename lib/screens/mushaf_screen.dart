import 'package:flutter/material.dart';

import '../models/surah.dart';
import '../models/verse.dart';
import '../services/quran_audio_controller.dart';
import '../services/quran_data_service.dart';
import '../services/reading_preferences_service.dart';
import '../theme/quran_theme.dart';
import '../widgets/mushaf_page_text.dart';
import '../widgets/mushaf_verse_marker.dart';

class MushafScreen extends StatefulWidget {
  final Surah surah;
  final int? initialVerseNumber;
  final int? initialPageNumber;
  final double fontSize;
  final bool isBookmarked;
  final VoidCallback onBookmarkToggle;
  final VoidCallback onBackClick;
  final VoidCallback onOpenAudioPlayer;
  final VoidCallback onOpenSettings;
  final bool useUthmanicScript;
  final Set<String> highlightedWords;
  final bool highlightPauseMarks;
  final ValueChanged<Surah>? onSurahChanged;

  const MushafScreen({
    super.key,
    required this.surah,
    this.initialVerseNumber,
    this.initialPageNumber,
    required this.fontSize,
    required this.isBookmarked,
    required this.onBookmarkToggle,
    required this.onBackClick,
    required this.onOpenAudioPlayer,
    required this.onOpenSettings,
    this.useUthmanicScript = true,
    this.highlightedWords = const {},
    this.highlightPauseMarks = true,
    this.onSurahChanged,
  });

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  static const int _totalMushafPages = 604;

  late PageController _pageController;
  late int _activeSurahNumber;
  late int _activeVerseNumber;
  late int _activePageNumber;
  late int _activeJuzNumber;
  bool _barsVisible = true;
  int? _lastAutoFollowedVerse;

  @override
  void initState() {
    super.initState();
    _syncPositionFromWidget(persist: true);
    _pageController = PageController(
      initialPage: (_activePageNumber - 1).clamp(0, _totalMushafPages - 1),
    );
    QuranAudioController.instance.addListener(_onAudioStateChanged);
  }

  @override
  void didUpdateWidget(covariant MushafScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final externalSurahChanged = oldWidget.surah.number != widget.surah.number &&
        _activeSurahNumber != widget.surah.number;
    final externalVerseChanged =
        oldWidget.initialVerseNumber != widget.initialVerseNumber &&
            widget.initialVerseNumber != null &&
            widget.initialVerseNumber != _activeVerseNumber;
    final externalPageChanged =
        oldWidget.initialPageNumber != widget.initialPageNumber &&
            widget.initialPageNumber != null &&
            widget.initialPageNumber != _activePageNumber;

    if (externalSurahChanged || externalVerseChanged || externalPageChanged) {
      _syncPositionFromWidget(persist: true);
      final targetIndex = (_activePageNumber - 1).clamp(0, _totalMushafPages - 1);
      if (_pageController.hasClients &&
          _pageController.page?.round() != targetIndex) {
        _pageController.jumpToPage(targetIndex);
      }
    }
  }

  @override
  void dispose() {
    QuranAudioController.instance.removeListener(_onAudioStateChanged);
    _pageController.dispose();
    super.dispose();
  }

  void _onAudioStateChanged() {
    if (!mounted) return;
    final audio = QuranAudioController.instance;
    final playingVerseNum = audio.playingVerseNumber;
    final playingSurah = audio.currentSurah;
    if (!audio.isPlaying ||
        playingVerseNum == null ||
        playingSurah == null ||
        playingVerseNum == _lastAutoFollowedVerse) {
      return;
    }

    _lastAutoFollowedVerse = playingVerseNum;
    final verse = QuranDataService.instance.getVerse(
      playingSurah.number,
      playingVerseNum,
    );
    if (verse != null &&
        verse.page != _activePageNumber &&
        _pageController.hasClients) {
      final targetIndex = (verse.page - 1).clamp(0, _totalMushafPages - 1);
      _pageController.animateToPage(
        targetIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _syncPositionFromWidget({required bool persist}) {
    final quranService = QuranDataService.instance;
    final surahVerses = widget.surah.verses.isNotEmpty
        ? widget.surah.verses
        : quranService.getVersesForSurah(widget.surah.number);

    final requestedVerse = widget.initialVerseNumber ?? 1;
    final verseMatch = surahVerses.isEmpty
        ? null
        : surahVerses.firstWhere(
            (v) => v.numberInSurah == requestedVerse,
            orElse: () => surahVerses.first,
          );

    _activeSurahNumber = widget.surah.number;
    _activeVerseNumber = verseMatch?.numberInSurah ?? requestedVerse;
    _activePageNumber =
        (verseMatch?.page ?? widget.initialPageNumber ?? widget.surah.startPage)
            .clamp(1, _totalMushafPages);
    _activeJuzNumber = verseMatch?.juz ?? widget.surah.juzNumber;

    if (persist) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ReadingPreferencesService.instance.saveLastReadPosition(
          surahNumber: _activeSurahNumber,
          verseNumber: _activeVerseNumber,
          pageNumber: _activePageNumber,
        );
      });
    }
  }

  void _onPageChanged(int pageIndex) {
    final pageNumber = pageIndex + 1;
    final quranService = QuranDataService.instance;
    final pageVerses = quranService.getVersesByPage(pageNumber);

    if (pageVerses.isEmpty) {
      setState(() => _activePageNumber = pageNumber);
      return;
    }

    final firstVerse = pageVerses.first;
    final surahChanged = firstVerse.surahNumber != _activeSurahNumber;

    setState(() {
      _activePageNumber = pageNumber;
      _activeSurahNumber = firstVerse.surahNumber;
      _activeVerseNumber = firstVerse.numberInSurah;
      _activeJuzNumber = firstVerse.juz;
    });

    ReadingPreferencesService.instance.saveLastReadPosition(
      surahNumber: _activeSurahNumber,
      verseNumber: _activeVerseNumber,
      pageNumber: _activePageNumber,
    );

    if (surahChanged) {
      final newSurah = quranService.getSurahByNumber(_activeSurahNumber);
      if (newSurah != null) {
        Future.microtask(() {
          if (mounted) widget.onSurahChanged?.call(newSurah);
        });
      }
    }
  }

  void _selectVerse(Verse verse) {
    final surahChanged = verse.surahNumber != _activeSurahNumber;
    setState(() {
      _activeSurahNumber = verse.surahNumber;
      _activeVerseNumber = verse.numberInSurah;
      _activePageNumber = verse.page;
      _activeJuzNumber = verse.juz;
    });

    ReadingPreferencesService.instance.saveLastReadPosition(
      surahNumber: verse.surahNumber,
      verseNumber: verse.numberInSurah,
      pageNumber: verse.page,
    );

    if (surahChanged) {
      final newSurah =
          QuranDataService.instance.getSurahByNumber(verse.surahNumber);
      if (newSurah != null) {
        widget.onSurahChanged?.call(newSurah);
      }
    }
  }

  Future<void> _onVerseTapped(Verse verse) async {
    _selectVerse(verse);
    if (!_barsVisible) {
      setState(() => _barsVisible = true);
    }

    final targetSurah =
        QuranDataService.instance.getSurahByNumber(verse.surahNumber) ??
            widget.surah;
    final ok =
        await QuranAudioController.instance.playFromVerse(targetSurah, verse);
    if (!mounted) return;

    if (!ok) {
      final errorMsg = QuranAudioController.instance.errorMessage ??
          'تعذر تشغيل تلاوة الآية ${toArabicIndicDigits(verse.numberInSurah)}';
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          action: SnackBarAction(
            label: 'إعادة المحاولة',
            onPressed: () => _onVerseTapped(verse),
          ),
        ),
      );
    } else {
      final modeText = QuranAudioController.instance.isSingleVerseMode
          ? 'تلاوة الآية'
          : 'تلاوة متصلة من الآية';
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            '$modeText ${toArabicIndicDigits(verse.numberInSurah)} • سورة ${targetSurah.nameArabic} (الشيخ المنشاوي)',
          ),
        ),
      );
    }
  }

  void _toggleBars() {
    setState(() => _barsVisible = !_barsVisible);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quranService = QuranDataService.instance;
    final prefsService = ReadingPreferencesService.instance;

    final isDark = theme.brightness == Brightness.dark;
    final isSepia =
        !isDark && theme.scaffoldBackgroundColor == QuranTheme.sepiaBackground;

    final paperColor = isDark
        ? QuranTheme.mushafDarkPaper
        : isSepia
            ? QuranTheme.sepiaBackground
            : QuranTheme.mushafPaperBackground;

    final inkColor = isDark
        ? QuranTheme.mushafDarkInk
        : isSepia
            ? QuranTheme.sepiaText
            : QuranTheme.mushafInk;

    final frameColor = isDark
        ? QuranTheme.warmGold.withValues(alpha: 0.35)
        : QuranTheme.mushafGoldFrame.withValues(alpha: 0.55);

    final overlaySurface = isDark
        ? QuranTheme.darkSurface.withValues(alpha: 0.94)
        : paperColor.withValues(alpha: 0.95);

    return ListenableBuilder(
      listenable: Listenable.merge([prefsService, QuranAudioController.instance]),
      builder: (context, _) {
        final activeSurah =
            quranService.getSurahByNumber(_activeSurahNumber) ?? widget.surah;
        final isSurahBookmarked = (activeSurah.number == widget.surah.number &&
                widget.isBookmarked) ||
            prefsService.isSurahBookmarked(activeSurah.number);
        final isActiveVerseBookmarked = prefsService.isVerseBookmarked(
          activeSurah.number,
          _activeVerseNumber,
        );

        final hasIndexedPages = quranService.getVersesByPage(1).isNotEmpty;

        return Scaffold(
          backgroundColor: paperColor,
          body: Stack(
            children: [
              // Full-bleed Mushaf Sheet Area (RTL horizontal swipe across 604 pages)
              Positioned.fill(
                child: SafeArea(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggleBars,
                    child: hasIndexedPages
                        ? PageView.builder(
                            controller: _pageController,
                            itemCount: _totalMushafPages,
                            onPageChanged: _onPageChanged,
                            itemBuilder: (context, index) {
                              final pageNumber = index + 1;
                              final pageVerses =
                                  quranService.getVersesByPage(pageNumber);
                              return _buildMushafPage(
                                context: context,
                                pageNumber: pageNumber,
                                pageVerses: pageVerses,
                                paperColor: paperColor,
                                inkColor: inkColor,
                                frameColor: frameColor,
                                isDark: isDark,
                                prefsService: prefsService,
                                quranService: quranService,
                              );
                            },
                          )
                        : _buildMushafPage(
                            context: context,
                            pageNumber: _activePageNumber,
                            pageVerses: activeSurah.verses,
                            paperColor: paperColor,
                            inkColor: inkColor,
                            frameColor: frameColor,
                            isDark: isDark,
                            prefsService: prefsService,
                            quranService: quranService,
                          ),
                  ),
                ),
              ),

              // Unobtrusive Top Overlay Bar
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  ignoring: !_barsVisible,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    opacity: _barsVisible ? 1.0 : 0.0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: overlaySurface,
                        border: Border(
                          bottom: BorderSide(
                            color: frameColor.withValues(alpha: 0.45),
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: Icon(
                                  Icons.arrow_back,
                                  color: theme.colorScheme.primary,
                                ),
                                onPressed: widget.onBackClick,
                              ),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      activeSurah.nameArabic,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.primary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      "الجزء $_activeJuzNumber • صفحة $_activePageNumber • آية $_activeVerseNumber",
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: inkColor.withValues(alpha: 0.65),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: isActiveVerseBookmarked
                                        ? "إزالة علامة الآية"
                                        : "حفظ علامة الآية",
                                    icon: Icon(
                                      isActiveVerseBookmarked
                                          ? Icons.bookmark
                                          : Icons.bookmark_border,
                                      size: 21,
                                      color: isActiveVerseBookmarked
                                          ? QuranTheme.mushafCrimson
                                          : theme.colorScheme.secondary,
                                    ),
                                    onPressed: () async {
                                      final verse = quranService.getVerse(
                                        activeSurah.number,
                                        _activeVerseNumber,
                                      );
                                      if (verse == null) return;
                                      final added = await prefsService
                                          .toggleVerseBookmark(
                                        activeSurah,
                                        verse,
                                      );
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          duration: const Duration(seconds: 2),
                                          content: Text(
                                            added
                                                ? 'تم حفظ آية ${verse.numberInSurah} من سورة ${activeSurah.nameArabic}'
                                                : 'تمت إزالة علامة آية ${verse.numberInSurah}',
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: Text(
                                      isSurahBookmarked ? "★" : "☆",
                                      style: TextStyle(
                                        fontSize: 22,
                                        color: theme.colorScheme.secondary,
                                      ),
                                    ),
                                    onPressed: () {
                                      if (activeSurah.number ==
                                          widget.surah.number) {
                                        widget.onBookmarkToggle();
                                      } else {
                                        prefsService
                                            .toggleSurahBookmark(activeSurah);
                                      }
                                    },
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.play_arrow,
                                      color: theme.colorScheme.primary,
                                    ),
                                    onPressed: widget.onOpenAudioPlayer,
                                  ),
                                  IconButton(
                                    tooltip: 'إخفاء الأشرطة للقراءة',
                                    icon: Icon(
                                      Icons.fullscreen,
                                      color: inkColor.withValues(alpha: 0.7),
                                    ),
                                    onPressed: _toggleBars,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Unobtrusive Bottom Mini Player & Settings Bar
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  ignoring: !_barsVisible,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    opacity: _barsVisible ? 1.0 : 0.0,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: _buildMiniPlayerBar(
                          context: context,
                          theme: theme,
                          activeSurah: activeSurah,
                          overlaySurface: overlaySurface,
                          frameColor: frameColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMushafPage({
    required BuildContext context,
    required int pageNumber,
    required List<Verse> pageVerses,
    required Color paperColor,
    required Color inkColor,
    required Color frameColor,
    required bool isDark,
    required ReadingPreferencesService prefsService,
    required QuranDataService quranService,
  }) {
    if (pageVerses.isEmpty) {
      return Center(
        child: Text(
          "جاري تحميل آيات الصفحة...",
          style: TextStyle(color: inkColor.withValues(alpha: 0.7)),
        ),
      );
    }

    final firstVerse = pageVerses.first;
    final pageSurah = quranService.getSurahByNumber(firstVerse.surahNumber);
    final sections = _groupVersesBySurah(pageVerses, quranService);
    final topBarClearance = _barsVisible ? 64.0 : 8.0;
    final bottomBarClearance = _barsVisible ? 76.0 : 12.0;

    return Container(
      color: paperColor,
      padding: EdgeInsets.fromLTRB(
        10,
        topBarClearance,
        10,
        bottomBarClearance,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? paperColor : QuranTheme.mushafPaperCream,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: frameColor, width: 1.1),
        ),
        padding: const EdgeInsets.all(3),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: frameColor.withValues(alpha: 0.45),
              width: 0.6,
            ),
          ),
          child: Column(
            children: [
              // Subtle printed-Mushaf running header (Surah name & Juz)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الجزء ${toArabicIndicDigits(firstVerse.juz)}',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 12,
                        color: inkColor.withValues(alpha: 0.6),
                      ),
                    ),
                    Text(
                      pageSurah?.nameUthmani ??
                          'سُورَةُ ${widget.surah.nameArabic}',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: inkColor.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 6,
                thickness: 0.5,
                indent: 14,
                endIndent: 14,
                color: frameColor.withValues(alpha: 0.45),
              ),

              // Main Uthmanic Mushaf text sheet
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final section in sections) ...[
                        if (section.startsSurah && section.surah != null)
                          MushafSurahHeader(
                            surah: section.surah!,
                            fontSize: widget.fontSize,
                            isDark: isDark,
                          ),
                        MushafContinuousTextBlock(
                          verses: section.verses,
                          fontSize: widget.fontSize,
                          useUthmanicScript: widget.useUthmanicScript,
                          textColor: inkColor,
                          highlightColor: QuranTheme.mushafCrimson,
                          isDark: isDark,
                          activeVerseNumber: _activeVerseNumber,
                          activeSurahNumber: _activeSurahNumber,
                          playingVerseNumber:
                              (QuranAudioController.instance.isPlaying &&
                                      QuranAudioController
                                              .instance.currentSurah?.number ==
                                          section.surahNumber)
                                  ? QuranAudioController
                                      .instance.playingVerseNumber
                                  : null,
                          bookmarkedVerseNumbers: {
                            for (final v in section.verses)
                              if (prefsService.isVerseBookmarked(
                                v.surahNumber,
                                v.numberInSurah,
                              ))
                                v.numberInSurah,
                          },
                          highlightedWords: widget.highlightedWords,
                          highlightPauseMarks: widget.highlightPauseMarks,
                          onVerseTap: _onVerseTapped,
                          onVerseMarkerTap: _onVerseTapped,
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ),

              // Printed-Mushaf centered Arabic-Indic page footer
              Padding(
                padding: const EdgeInsets.only(bottom: 6, top: 2),
                child: Text(
                  toArabicIndicDigits(pageNumber),
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: inkColor.withValues(alpha: 0.65),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<_PageSurahSection> _groupVersesBySurah(
    List<Verse> pageVerses,
    QuranDataService quranService,
  ) {
    final sections = <_PageSurahSection>[];
    for (final verse in pageVerses) {
      if (sections.isEmpty || sections.last.surahNumber != verse.surahNumber) {
        sections.add(
          _PageSurahSection(
            surahNumber: verse.surahNumber,
            surah: quranService.getSurahByNumber(verse.surahNumber),
            verses: [verse],
          ),
        );
      } else {
        sections.last.verses.add(verse);
      }
    }
    return sections;
  }

  Widget _buildMiniPlayerBar({
    required BuildContext context,
    required ThemeData theme,
    required Surah activeSurah,
    required Color overlaySurface,
    required Color frameColor,
  }) {
    return ListenableBuilder(
      listenable: QuranAudioController.instance,
      builder: (context, _) {
        final audio = QuranAudioController.instance;
        final isCurrentSurahLoaded =
            audio.currentSurah?.number == activeSurah.number && audio.hasSource;
        final isPlayingThisSurah = isCurrentSurahLoaded && audio.isPlaying;
        final activeAudioSurah = audio.currentSurah ?? activeSurah;

        final String statusSubtitle;
        if (audio.isDownloading) {
          statusSubtitle =
              "جاري تحميل سورة ${activeAudioSurah.nameArabic} • ${audio.downloadStatusText}";
        } else if (audio.isLoading) {
          statusSubtitle = "جاري تحميل التلاوة...";
        } else if (isCurrentSurahLoaded && audio.duration > Duration.zero) {
          final versePart = audio.activeVerseNumber != null
              ? ' • آية ${toArabicIndicDigits(audio.activeVerseNumber!)}'
              : '';
          statusSubtitle =
              "سورة ${activeAudioSurah.nameArabic}$versePart • ${QuranAudioController.formatDuration(audio.position)} / ${QuranAudioController.formatDuration(audio.duration)}";
        } else if (audio.hasSource && audio.currentSurah != null) {
          statusSubtitle =
              "التلاوة المرتلة • سورة ${audio.currentSurah!.nameArabic}";
        } else {
          statusSubtitle = "التلاوة المرتلة";
        }

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: overlaySurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: frameColor.withValues(alpha: 0.45),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: widget.onOpenAudioPlayer,
                      child: Row(
                        children: [
                          IconButton(
                            icon: audio.isDownloading
                                ? Icon(
                                    Icons.close,
                                    color: theme.colorScheme.error,
                                  )
                                : audio.isLoading
                                    ? SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: theme.colorScheme.primary,
                                        ),
                                      )
                                    : Icon(
                                        isPlayingThisSurah
                                            ? Icons.pause
                                            : Icons.play_arrow,
                                        color: theme.colorScheme.primary,
                                      ),
                            onPressed: audio.isDownloading
                                ? audio.cancelDownload
                                : audio.isLoading
                                    ? null
                                    : () async {
                                        if (isCurrentSurahLoaded) {
                                          await audio.togglePlayPause();
                                        } else {
                                          final ok = await audio.loadSurah(
                                            activeSurah,
                                            autoPlay: true,
                                            downloadIfMissing: true,
                                          );
                                          if (!ok && context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .hideCurrentSnackBar();
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  audio.errorMessage ??
                                                      'تعذر تشغيل سورة ${activeSurah.nameArabic}',
                                                ),
                                                action: SnackBarAction(
                                                  label: 'إعادة المحاولة',
                                                  onPressed: () =>
                                                      audio.retryCurrentSurah(),
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      },
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "الشيخ محمد صديق المنشاوي",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  statusSubtitle,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                    ),
                    onPressed: () =>
                        audio.setContinuousMode(audio.isSingleVerseMode),
                    child: Text(
                      audio.isSingleVerseMode ? 'آية' : 'متصل',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.settings,
                      color: theme.colorScheme.secondary,
                    ),
                    onPressed: widget.onOpenSettings,
                  ),
                ],
              ),
              if (audio.isDownloading)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: audio.downloadProgress,
                    minHeight: 3,
                    backgroundColor:
                        theme.colorScheme.secondary.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      theme.colorScheme.primary,
                    ),
                  ),
                )
              else if (isCurrentSurahLoaded && audio.duration > Duration.zero)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: audio.progress,
                    minHeight: 3,
                    backgroundColor:
                        theme.colorScheme.secondary.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      theme.colorScheme.primary,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PageSurahSection {
  final int surahNumber;
  final Surah? surah;
  final List<Verse> verses;

  _PageSurahSection({
    required this.surahNumber,
    required this.surah,
    required this.verses,
  });

  bool get startsSurah =>
      verses.isNotEmpty && verses.first.numberInSurah == 1;
}
