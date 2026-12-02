import 'package:flutter/material.dart';
import '../models/surah.dart';
import '../services/quran_audio_controller.dart';
import '../services/reading_preferences_service.dart';
import '../theme/quran_theme.dart';
import '../widgets/app_logo.dart';

class AudioPlayerScreen extends StatefulWidget {
  final Surah surah;
  final VoidCallback onBackClick;
  final bool autoPlay;
  final ValueChanged<Surah>? onSurahChanged;

  const AudioPlayerScreen({
    super.key,
    required this.surah,
    required this.onBackClick,
    this.autoPlay = false,
    this.onSurahChanged,
  });

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen> {
  final QuranAudioController _controller = QuranAudioController.instance;
  double? _draggingProgress;
  int? _lastNotifiedSurahNumber;

  @override
  void initState() {
    super.initState();
    _lastNotifiedSurahNumber = widget.surah.number;
    _controller.addListener(_handleControllerUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncSurahIfNeeded();
    });
  }

  @override
  void didUpdateWidget(covariant AudioPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surah.number != widget.surah.number) {
      _lastNotifiedSurahNumber = widget.surah.number;
      _draggingProgress = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncSurahIfNeeded();
      });
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerUpdate);
    super.dispose();
  }

  void _handleControllerUpdate() {
    final active = _controller.currentSurah;
    if (active != null &&
        _lastNotifiedSurahNumber != null &&
        active.number != _lastNotifiedSurahNumber) {
      _lastNotifiedSurahNumber = active.number;
      Future.microtask(() {
        if (mounted) {
          widget.onSurahChanged?.call(active);
        }
      });
    }
  }

  Future<void> _syncSurahIfNeeded() async {
    final current = _controller.currentSurah;
    if (current?.number != widget.surah.number || !_controller.hasSource) {
      await _controller.loadSurah(
        widget.surah,
        autoPlay: widget.autoPlay,
        downloadIfMissing: widget.autoPlay,
      );
    } else if (widget.autoPlay && !_controller.isPlaying) {
      await _controller.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final activeSurah = _controller.currentSurah ?? widget.surah;
        final sliderValue = _draggingProgress ?? _controller.progress;
        final elapsedText =
            QuranAudioController.formatDuration(_controller.position);
        final remainingText = _controller.duration > Duration.zero
            ? '-${QuranAudioController.formatDuration(_controller.remaining)}'
            : '00:00';

        return Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 48.0).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Top Bar
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.arrow_back,
                              color: theme.colorScheme.primary,
                            ),
                            onPressed: widget.onBackClick,
                          ),
                          Text(
                            "مشغل التلاوة",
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
                              color: theme.colorScheme.secondary,
                            ),
                            onPressed: () {
                              final nextMode = theme.brightness == Brightness.dark ? 'light' : 'dark';
                              ReadingPreferencesService.instance.setThemeMode(nextMode);
                            },
                          ),
                        ],
                      ),

                      // Circular Artwork Emblem featuring the official App Logo
                      Column(
                        children: [
                          Container(
                            width: 156,
                            height: 156,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.brightness == Brightness.dark
                                  ? theme.colorScheme.surface
                                  : QuranTheme.mushafPaperBackground,
                              border: Border.all(
                                color: theme.brightness == Brightness.dark
                                    ? QuranTheme.warmGold
                                    : QuranTheme.secondaryGold,
                                width: 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: theme.colorScheme.primary
                                      .withValues(alpha: 0.16),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: AppLogo(size: 120),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            "الشيخ محمد صديق المنشاوي",
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurface,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "المصحف المرتل - سورة ${activeSurah.nameArabic} (${_controller.hasSource ? 'محفوظة بدون إنترنت' : 'تحميل لمرة واحدة'})",
                            style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.7),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),

                      if (_controller.notificationPermissionNotice != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: QuranTheme.secondaryGold
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.notifications_off_outlined,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _controller.notificationPermissionNotice!,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                              TextButton(
                                onPressed: _controller.openNotificationSettings,
                                child: const Text(
                                  'الإعدادات',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // First-time download progress card (dio -> app documents dir)
                      if (_controller.isDownloading)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: 0.3),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'جاري تحميل سورة ${activeSurah.nameArabic} للاستماع بدون إنترنت...',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: _controller.downloadProgress,
                                  minHeight: 6,
                                  backgroundColor: theme.colorScheme.secondary
                                      .withValues(alpha: 0.25),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _controller.downloadStatusText,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.75),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: _controller.cancelDownload,
                                    icon: const Icon(Icons.close, size: 16),
                                    label: const Text('إلغاء'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                      // Offline / missing file notice with retry button
                      if (!_controller.isDownloading &&
                          _controller.errorMessage != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color:
                                theme.colorScheme.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: theme.colorScheme.error
                                  .withValues(alpha: 0.3),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                _controller.errorMessage!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurface,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: _controller.retryCurrentSurah,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('تحميل / إعادة المحاولة'),
                              ),
                            ],
                          ),
                        ),

                      // Progress Slider & Timestamps (Elapsed / Remaining)
                      Column(
                        children: [
                          Slider(
                            value: sliderValue.clamp(0.0, 1.0),
                            onChanged: _controller.hasSource
                                ? (value) =>
                                    setState(() => _draggingProgress = value)
                                : null,
                            onChangeEnd: _controller.hasSource
                                ? (value) async {
                                    setState(() => _draggingProgress = null);
                                    await _controller.seekToProgress(value);
                                  }
                                : null,
                            activeColor: theme.colorScheme.primary,
                            inactiveColor: theme.colorScheme.secondary
                                .withValues(alpha: 0.3),
                          ),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 8.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  elapsedText,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                                Text(
                                  remainingText,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Playback Controls: Previous Surah, -10s, Play/Pause, +10s, Next Surah
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            tooltip: 'السورة السابقة',
                            onPressed: _controller.hasPreviousSurah
                                ? () => _controller.playPreviousSurah()
                                : null,
                            icon: Icon(
                              Icons.skip_next,
                              color: _controller.hasPreviousSurah
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurface
                                      .withValues(alpha: 0.3),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: _controller.hasSource
                                ? () => _controller.skipBackward()
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.colorScheme.surface,
                              foregroundColor: theme.colorScheme.onSurface,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            child: const Text("↺ 10s"),
                          ),
                          FloatingActionButton(
                            onPressed: _controller.isLoading
                                ? null
                                : () => _controller.togglePlayPause(
                                      fallbackSurah: activeSurah,
                                    ),
                            backgroundColor: theme.colorScheme.primary,
                            child: _controller.isLoading
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Icon(
                                    _controller.isPlaying
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    color: Colors.white,
                                  ),
                          ),
                          ElevatedButton(
                            onPressed: _controller.hasSource
                                ? () => _controller.skipForward()
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.colorScheme.surface,
                              foregroundColor: theme.colorScheme.onSurface,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            child: const Text("10s ↻"),
                          ),
                          IconButton(
                            tooltip: 'السورة التالية',
                            onPressed: _controller.hasNextSurah
                                ? () => _controller.playNextSurah()
                                : null,
                            icon: Icon(
                              Icons.skip_previous,
                              color: _controller.hasNextSurah
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurface
                                      .withValues(alpha: 0.3),
                            ),
                          ),
                        ],
                      ),

                      // Bottom Options Card
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            TextButton(
                              onPressed: _controller.cycleRepeatMode,
                              child: Text(
                                "التكرار: ${_controller.repeatModeLabel}",
                                style: TextStyle(
                                  color: theme.colorScheme.primary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _controller.cycleSpeed,
                              child: Text(
                                "السرعة: ${_controller.speedLabel}",
                                style: TextStyle(
                                  color: theme.colorScheme.secondary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _controller.cycleSleepTimer,
                              child: Text(
                                "🌙 ${_controller.isSleepTimerActive ? _controller.sleepTimerLabel : 'مؤقت النوم'}",
                                style: TextStyle(
                                  color: _controller.isSleepTimerActive
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.onSurface,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
