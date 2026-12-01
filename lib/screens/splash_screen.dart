import 'dart:async';
import 'package:flutter/material.dart';

import '../services/local_audio_path_service.dart';
import '../services/quran_data_service.dart';
import '../services/reading_preferences_service.dart';
import '../services/verse_timing_service.dart';
import '../theme/quran_theme.dart';
import '../widgets/app_logo.dart';

/// Offline splash screen displaying the app emblem while initializing
/// local Quran data, reading preferences, and downloaded audio state.
class SplashScreen extends StatefulWidget {
  final VoidCallback onInitialized;
  final Duration minimumDisplayDuration;

  const SplashScreen({
    super.key,
    required this.onInitialized,
    this.minimumDisplayDuration = const Duration(milliseconds: 650),
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();
    _initializeOfflineApp();
  }

  Future<void> _initializeOfflineApp() async {
    await Future.wait([
      QuranDataService.instance.loadQuranData(),
      VerseTimingService.instance.loadTimings(),
      ReadingPreferencesService.instance.init(),
      LocalAudioPathService.instance.initDownloadedIndex(),
      Future<void>.delayed(widget.minimumDisplayDuration),
    ]);
    if (!mounted) return;
    widget.onInitialized();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor =
        isDark ? QuranTheme.darkBackground : QuranTheme.mushafPaperBackground;
    final titleColor =
        isDark ? QuranTheme.mushafDarkInk : QuranTheme.primaryEmerald;
    final subtitleColor =
        isDark ? QuranTheme.warmGold : QuranTheme.textMuted;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const AppLogo(size: 132),
                  const SizedBox(height: 24),
                  Text(
                    'القرآن الكريم',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'المصحف الشريف • تلاوة الشيخ محمد صديق المنشاوي',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 14,
                      color: subtitleColor,
                    ),
                  ),
                  const SizedBox(height: 36),
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: QuranTheme.secondaryGold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
