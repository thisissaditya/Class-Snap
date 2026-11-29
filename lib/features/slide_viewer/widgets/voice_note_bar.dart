import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
import '../../../core/database/models/slide_item.dart';
import '../../../core/storage/local_file_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';

/// Sleek Voice Note Recorder & Player bar attached to a lecture slide.
///
/// Supports recording personal study explanations & exam reminders up to
/// **5 minutes (300 seconds)** max length.
class VoiceNoteBar extends StatefulWidget {
  const VoiceNoteBar({
    super.key,
    required this.slide,
    required this.onAttached,
    required this.onRemoved,
  });

  static const Duration maxDuration = Duration(minutes: 5);

  final SlideItem slide;
  final ValueChanged<String> onAttached;
  final VoidCallback onRemoved;

  @override
  State<VoiceNoteBar> createState() => _VoiceNoteBarState();
}

class _VoiceNoteBarState extends State<VoiceNoteBar> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  bool _isRecording = false;
  bool _isPlaying = false;
  Duration _elapsed = Duration.zero;
  Duration _playPosition = Duration.zero;
  Duration _playTotal = Duration.zero;
  String? _pendingRelPath;
  Timer? _recordTimer;
  StreamSubscription<PlayerState>? _playerSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;

  @override
  void initState() {
    super.initState();
    _playerSub = _player.playerStateStream.listen((state) {
      if (!mounted) return;
      final completed = state.processingState == ProcessingState.completed;
      if (completed) {
        _player.seek(Duration.zero);
        _player.pause();
      }
      setState(() {
        _isPlaying = state.playing && !completed;
      });
    });
    _posSub = _player.positionStream.listen((pos) {
      if (mounted) setState(() => _playPosition = pos);
    });
    _durSub = _player.durationStream.listen((dur) {
      if (mounted && dur != null) setState(() => _playTotal = dur);
    });
  }

  @override
  void didUpdateWidget(covariant VoiceNoteBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slide.id != widget.slide.id && _isPlaying) {
      _player.stop();
    }
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _playerSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    HapticFeedback.mediumImpact();
    if (_isPlaying) await _player.stop();

    if (kIsWeb) {
      _pendingRelPath = 'demo://memo_${DateTime.now().millisecondsSinceEpoch}';
      _beginRecordTimer();
      return;
    }

    final hasPerm = await _recorder.hasPermission();
    if (!hasPerm) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Microphone permission is required for voice notes.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final target = await LocalFileService.instance.createAudioMemoTarget(
      widget.slide.subjectId,
    );
    _pendingRelPath = target.relPath;

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 64000,
        sampleRate: 44100,
      ),
      path: target.absPath,
    );

    _beginRecordTimer();
  }

  void _beginRecordTimer() {
    setState(() {
      _isRecording = true;
      _elapsed = Duration.zero;
    });

    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      final next = _elapsed + const Duration(seconds: 1);
      if (next >= VoiceNoteBar.maxDuration) {
        setState(() => _elapsed = VoiceNoteBar.maxDuration);
        _stopRecording(hitLimit: true);
      } else {
        setState(() => _elapsed = next);
      }
    });
  }

  Future<void> _stopRecording({bool hitLimit = false}) async {
    _recordTimer?.cancel();
    HapticFeedback.selectionClick();

    if (!kIsWeb) {
      await _recorder.stop();
    }

    final relPath = _pendingRelPath;
    setState(() {
      _isRecording = false;
      if (_playTotal == Duration.zero) {
        _playTotal = _elapsed == Duration.zero
            ? const Duration(seconds: 1)
            : _elapsed;
      }
    });

    if (relPath != null) {
      widget.onAttached(relPath);
    }

    if (hitLimit && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('5:00 max voice note limit reached and saved.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _togglePlay() async {
    final audioRel = widget.slide.audioRelPath;
    if (audioRel == null || audioRel.isEmpty) return;
    HapticFeedback.selectionClick();

    if (kIsWeb || audioRel.startsWith('demo://')) {
      setState(() => _isPlaying = !_isPlaying);
      return;
    }

    if (_isPlaying) {
      await _player.pause();
    } else {
      final file = await LocalFileService.instance.resolveRelativeFile(audioRel);
      if (!await file.exists()) return;
      await _player.setFilePath(file.path);
      await _player.play();
    }
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final hasAudio = widget.slide.hasAudio;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.darkSurfaceElevated.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
        border: Border.all(
          color: _isRecording
              ? AppColors.coral.withValues(alpha: 0.6)
              : AppColors.darkBorder,
        ),
      ),
      child: Row(
        children: [
          if (_isRecording) ...[
            // Pulsing recording indicator
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: AppColors.coral,
                shape: BoxShape.circle,
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scaleXY(begin: 0.7, end: 1.25, duration: 550.ms),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Recording study note... ${_formatDuration(_elapsed)} / 05:00',
                style: AppTypography.tabular(
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            SpringTactile(
              onTap: _stopRecording,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.coral,
                  borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                ),
                child: const Text(
                  'Stop',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ] else if (hasAudio) ...[
            SpringTactile(
              onTap: _togglePlay,
              child: Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppColors.indigo,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Study Voice Note',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _playTotal > Duration.zero
                        ? '${_formatDuration(_playPosition)} / ${_formatDuration(_playTotal)}'
                        : 'Attached (max 05:00)',
                    style: AppTypography.tabular(
                      const TextStyle(
                        color: AppColors.darkTextMuted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Re-record voice note',
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.mic_none_rounded,
                color: AppColors.cyan,
                size: 19,
              ),
              onPressed: _startRecording,
            ),
            IconButton(
              tooltip: 'Delete voice note',
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.coral,
                size: 19,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                widget.onRemoved();
              },
            ),
          ] else ...[
            SpringTactile(
              onTap: _startRecording,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.cyan.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.cyan.withValues(alpha: 0.4),
                  ),
                ),
                child: const Icon(
                  Icons.mic_rounded,
                  color: AppColors.cyan,
                  size: 18,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Add Voice Note (max 5:00)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Record how to study & what to revise',
                    style: TextStyle(
                      color: AppColors.darkTextMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
