import 'package:path/path.dart' as p;

import 'local_audio_path_service.dart';

/// Backwards-compatible wrapper around [LocalAudioPathService].
class AudioStorageService {
  static final LocalAudioPathService _audioService =
      LocalAudioPathService.instance;

  /// Gets the local path where an Al-Minshawi audio file is stored for offline playback.
  static Future<String> getLocalAudioPath(String fileName) async {
    final audioDir = await _audioService.getDefaultAppAudioDirectory(
      createIfMissing: true,
    );
    return p.join(audioDir.path, fileName);
  }

  /// Checks if the audio file for a surah exists locally (offline).
  static Future<bool> isAudioAvailableLocally(int surahNumber) =>
      _audioService.isSurahAudioAvailable(surahNumber);
}
