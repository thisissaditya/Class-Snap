import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import '../permissions/permission_service.dart';
import '../storage/local_file_service.dart';

/// Shared microphone capture helper for 5-minute study voice notes across
/// Chrome Web (MediaRecorder `blob:` audio), Android (`.m4a`), and iOS (`.m4a`).
class VoiceAudioService {
  VoiceAudioService._();

  static const String webPendingToken = '__web_pending_recording__';

  /// Requests microphone permission and begins recording audio.
  ///
  /// Returns the relative `app_vault/` target path on native platforms, or
  /// [webPendingToken] on Web (since the final `blob:` URL is returned on stop).
  static Future<String> startRecording(
    AudioRecorder recorder, {
    required int subjectId,
  }) async {
    final granted =
        await PermissionService.instance.ensureMicrophonePermission();
    final hasPerm = granted || await recorder.hasPermission();
    if (!hasPerm) {
      throw const FormatException(
        'Microphone permission is required for voice notes. Allow it in App Settings if blocked.',
      );
    }

    if (kIsWeb) {
      final supportsOpus = await recorder.isEncoderSupported(AudioEncoder.opus);
      final config = supportsOpus
          ? const RecordConfig(
              encoder: AudioEncoder.opus,
              bitRate: 64000,
              sampleRate: 48000,
              numChannels: 1,
            )
          : const RecordConfig(
              encoder: AudioEncoder.wav,
              sampleRate: 44100,
              numChannels: 1,
            );
      await recorder.start(config, path: '');
      return webPendingToken;
    }

    final target =
        await LocalFileService.instance.createAudioMemoTarget(subjectId);
    await recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 96000,
        sampleRate: 44100,
        numChannels: 1,
        androidConfig: AndroidRecordConfig(
          useLegacy: true,
          manageBluetooth: false,
          audioSource: AndroidAudioSource.mic,
        ),
        iosConfig: IosRecordConfig(),
      ),
      path: target.absPath,
    );
    return target.relPath;
  }

  /// Stops active recording and returns the playable audio reference:
  /// - Web: browser `blob:` URL created by `MediaRecorder` / `MicRecorder`
  /// - Native: verified relative `app_vault/` `.m4a` path
  static Future<String?> stopRecording(
    AudioRecorder recorder, {
    String? pendingNativeRelPath,
  }) async {
    final stoppedPath = await recorder.stop();
    if (kIsWeb) {
      if (stoppedPath == null || stoppedPath.isEmpty) {
        return null;
      }
      return stoppedPath;
    }

    if (pendingNativeRelPath == null || pendingNativeRelPath.isEmpty) {
      return null;
    }
    try {
      final file = await LocalFileService.instance
          .resolveRelativeFile(pendingNativeRelPath);
      if (!await file.exists() || await file.length() == 0) {
        return null;
      }
      return pendingNativeRelPath;
    } catch (_) {
      return null;
    }
  }
}
