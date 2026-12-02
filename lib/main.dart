import 'dart:async';

import 'package:flutter/material.dart';
import 'models/surah.dart';
import 'screens/audio_player_screen.dart';
import 'screens/bookmarks_screen.dart';
import 'screens/home_screen.dart';
import 'screens/mushaf_screen.dart';
import 'screens/splash_screen.dart';
import 'services/local_audio_path_service.dart';
import 'services/quran_audio_controller.dart';
import 'services/quran_data_service.dart';
import 'services/reading_preferences_service.dart';
import 'theme/quran_theme.dart';
import 'widgets/settings_bottom_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QuranApp());
}

class QuranApp extends StatefulWidget {
  final bool showSplash;

  const QuranApp({
    super.key,
    this.showSplash = true,
  });

  @override
  State<QuranApp> createState() => _QuranAppState();
}

class _QuranAppState extends State<QuranApp> {
  // Navigation State: 0 = Home, 1 = Mushaf, 2 = AudioPlayer, 3 = Bookmarks
  late bool _showingSplash;
  int _currentScreen = 0;
  int _audioReturnScreen = 0;
  late Surah _selectedSurah;
  int? _selectedVerseNumber;
  int? _selectedPageNumber;
  bool _autoPlayAudioOnOpen = false;

  final ReadingPreferencesService _prefsService =
      ReadingPreferencesService.instance;

  @override
  void initState() {
    super.initState();
    _showingSplash = widget.showSplash;
    _syncSelectedFromPrefs();
    QuranAudioController.instance.addListener(_syncFromBackgroundAudio);
    if (!widget.showSplash) {
      unawaited(LocalAudioPathService.instance.initDownloadedIndex());
    }
  }

  void _syncFromBackgroundAudio() {
    if (!mounted) return;
    final audio = QuranAudioController.instance;
    final playingSurah = audio.currentSurah;
    if (audio.isPlaying &&
        playingSurah != null &&
        playingSurah.number != _selectedSurah.number) {
      setState(() {
        _selectedSurah = playingSurah;
        _selectedVerseNumber = audio.playingVerseNumber ?? 1;
        _selectedPageNumber = playingSurah.startPage;
      });
    }
  }

  void _syncSelectedFromPrefs() {
    final lastRead = _prefsService.lastReadPosition;
    _selectedSurah =
        QuranDataService.instance.getSurahByNumber(lastRead.surahNumber) ??
            QuranDataService.instance.surahs.first;
    _selectedVerseNumber = lastRead.verseNumber;
    _selectedPageNumber = lastRead.pageNumber;
  }

  void _onSplashComplete() {
    if (!mounted) return;
    setState(() {
      _syncSelectedFromPrefs();
      _showingSplash = false;
    });
  }

  @override
  void dispose() {
    QuranAudioController.instance.removeListener(_syncFromBackgroundAudio);
    unawaited(QuranAudioController.instance.disposePlayerResources());
    super.dispose();
  }

  void _openMushaf(
    Surah surah, {
    int? verseNumber,
    int? pageNumber,
  }) {
    setState(() {
      _selectedSurah = surah;
      _selectedVerseNumber = verseNumber ?? 1;
      _selectedPageNumber = pageNumber ?? surah.startPage;
      _currentScreen = 1;
    });
  }

  void _openAudioPlayer(Surah surah, {bool autoPlay = false}) {
    setState(() {
      if (_currentScreen != 2) {
        _audioReturnScreen = _currentScreen;
      }
      _selectedSurah = surah;
      _autoPlayAudioOnOpen = autoPlay;
      _currentScreen = 2;
    });
  }

  void _handleBackNavigation() {
    if (_currentScreen == 2) {
      setState(() => _currentScreen = _audioReturnScreen);
    } else if (_currentScreen != 0) {
      setState(() => _currentScreen = 0);
    }
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: SettingsBottomSheet(
            currentFontSize: _prefsService.fontSize,
            onFontSizeChanged: _prefsService.setFontSize,
            currentThemeMode: _prefsService.themeMode,
            onThemeModeChanged: _prefsService.setThemeMode,
            useUthmanicScript: _prefsService.useUthmanicScript,
            onUthmanicScriptChanged: _prefsService.setUseUthmanicScript,
            currentSpeed: _prefsService.audioSpeed,
            onSpeedChanged: (speed) async {
              await _prefsService.setAudioSpeed(speed);
              await QuranAudioController.instance.setSpeed(speed);
            },
            currentRepeatMode: _prefsService.repeatMode,
            onRepeatModeChanged: (mode) async {
              await _prefsService.setRepeatMode(mode);
              await QuranAudioController.instance.setRepeatMode(mode);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _prefsService,
      builder: (context, _) {
        final themeKey = _prefsService.themeMode;
        return MaterialApp(
          title: 'القرآن الكريم',
          debugShowCheckedModeBanner: false,
          theme: themeKey == 'sepia'
              ? QuranTheme.sepiaTheme
              : QuranTheme.lightTheme,
          darkTheme: QuranTheme.darkTheme,
          themeMode: _getThemeMode(themeKey),
          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: _showingSplash
              ? SplashScreen(onInitialized: _onSplashComplete)
              : PopScope(
                  canPop: _currentScreen == 0,
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop) {
                      _handleBackNavigation();
                    }
                  },
                  child: _getScreen(context),
                ),
        );
      },
    );
  }

  ThemeMode _getThemeMode(String themeKey) {
    switch (themeKey) {
      case 'light':
      case 'sepia':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Widget _getScreen(BuildContext context) {
    switch (_currentScreen) {
      case 1:
        return MushafScreen(
          surah: _selectedSurah,
          initialVerseNumber: _selectedVerseNumber,
          initialPageNumber: _selectedPageNumber,
          fontSize: _prefsService.fontSize,
          useUthmanicScript: _prefsService.useUthmanicScript,
          isBookmarked:
              _prefsService.isSurahBookmarked(_selectedSurah.number),
          onBookmarkToggle: () =>
              _prefsService.toggleSurahBookmark(_selectedSurah),
          onBackClick: () => setState(() => _currentScreen = 0),
          onOpenAudioPlayer: () =>
              _openAudioPlayer(_selectedSurah, autoPlay: false),
          onOpenSettings: () => _showSettings(context),
          onSurahChanged: (newSurah) {
            if (!mounted) return;
            setState(() {
              _selectedSurah = newSurah;
              _selectedVerseNumber = 1;
              _selectedPageNumber = newSurah.startPage;
            });
          },
        );
      case 2:
        return AudioPlayerScreen(
          surah: _selectedSurah,
          autoPlay: _autoPlayAudioOnOpen,
          onSurahChanged: (newSurah) {
            if (!mounted) return;
            setState(() {
              _selectedSurah = newSurah;
              _selectedVerseNumber = 1;
              _selectedPageNumber = newSurah.startPage;
            });
          },
          onBackClick: () => setState(() => _currentScreen = _audioReturnScreen),
        );
      case 3:
        return Scaffold(
          appBar: AppBar(
            title: const Text("العلامات المحفوظة"),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => setState(() => _currentScreen = 0),
            ),
          ),
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: BookmarksScreen(
              bookmarks: _prefsService.bookmarks,
              onBookmarkClick: (surah, {verseNumber, pageNumber}) =>
                  _openMushaf(
                surah,
                verseNumber: verseNumber,
                pageNumber: pageNumber,
              ),
              onRemoveBookmark: (bookmark) =>
                  _prefsService.removeBookmark(bookmark.id),
            ),
          ),
        );
      case 0:
      default:
        return HomeScreen(
          onSurahClick: _openMushaf,
          onPlayAudioClick: (surah) => _openAudioPlayer(surah, autoPlay: true),
          onNavigateBookmarks: () => setState(() => _currentScreen = 3),
        );
    }
  }
}
