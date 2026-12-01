import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

/// Bridges Android/iOS system media notifications, lock-screen controls, and
/// headset buttons (`audio_service`) with [QuranAudioController].
class QuranAudioHandler extends BaseAudioHandler with SeekHandler {
  final Future<void> Function() onPlay;
  final Future<void> Function() onPause;
  final Future<void> Function() onStop;
  final Future<void> Function(Duration position) onSeek;
  final Future<void> Function() onSkipToNext;
  final Future<void> Function() onSkipToPrevious;
  final Future<void> Function() onFastForward;
  final Future<void> Function() onRewind;
  final Future<void> Function(double speed) onSetSpeed;
  final Future<void> Function(AudioServiceRepeatMode repeatMode)
      onSetRepeatMode;

  QuranAudioHandler({
    required this.onPlay,
    required this.onPause,
    required this.onStop,
    required this.onSeek,
    required this.onSkipToNext,
    required this.onSkipToPrevious,
    required this.onFastForward,
    required this.onRewind,
    required this.onSetSpeed,
    required this.onSetRepeatMode,
  });

  /// Updates the system media notification metadata.
  void updateNowPlaying({
    required int surahNumber,
    required String title,
    required String artist,
    required Duration duration,
    Uri? artUri,
  }) {
    mediaItem.add(
      MediaItem(
        id: 'surah_${surahNumber.toString().padLeft(3, '0')}',
        album: 'المصحف المرتل',
        title: title,
        artist: artist,
        duration: duration > Duration.zero ? duration : null,
        artUri: artUri,
      ),
    );
  }

  /// Broadcasts the current playback state and notification controls.
  void broadcastState({
    required bool playing,
    required AudioProcessingState processingState,
    required Duration position,
    required double speed,
    required AudioServiceRepeatMode repeatMode,
    required bool canSkipPrevious,
    required bool canSkipNext,
  }) {
    final controls = <MediaControl>[
      if (canSkipPrevious) MediaControl.skipToPrevious,
      playing ? MediaControl.pause : MediaControl.play,
      MediaControl.stop,
      if (canSkipNext) MediaControl.skipToNext,
    ];

    final compactIndices = <int>[];
    if (canSkipPrevious) {
      compactIndices.add(0); // skipToPrevious
      compactIndices.add(1); // play/pause
      if (canSkipNext) {
        compactIndices.add(3); // skipToNext
      }
    } else {
      compactIndices.add(0); // play/pause
      compactIndices.add(1); // stop
      if (canSkipNext) {
        compactIndices.add(2); // skipToNext
      }
    }

    playbackState.add(
      PlaybackState(
        controls: controls,
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.stop,
        },
        androidCompactActionIndices: compactIndices.take(3).toList(),
        processingState: processingState,
        playing: playing,
        updatePosition: position,
        bufferedPosition: position,
        speed: speed,
        repeatMode: repeatMode,
      ),
    );
  }

  /// Clears the active media notification when playback is stopped/dismissed.
  void clearNotificationState() {
    mediaItem.add(null);
    playbackState.add(
      PlaybackState(
        processingState: AudioProcessingState.idle,
        playing: false,
        controls: const [],
        updatePosition: Duration.zero,
      ),
    );
  }

  @override
  Future<void> play() => onPlay();

  @override
  Future<void> pause() => onPause();

  @override
  Future<void> stop() async {
    await onStop();
    clearNotificationState();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => onSeek(position);

  @override
  Future<void> skipToNext() => onSkipToNext();

  @override
  Future<void> skipToPrevious() => onSkipToPrevious();

  @override
  Future<void> fastForward() => onFastForward();

  @override
  Future<void> rewind() => onRewind();

  @override
  Future<void> setSpeed(double speed) => onSetSpeed(speed);

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) =>
      onSetRepeatMode(repeatMode);

  @override
  Future<void> onTaskRemoved() async {
    if (!playbackState.value.playing) {
      await stop();
    }
  }

  @visibleForTesting
  PlaybackState get currentPlaybackState => playbackState.value;
}
