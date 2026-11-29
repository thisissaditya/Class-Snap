import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../dashboard/providers/subjects_provider.dart';
import '../dashboard/widgets/subject_picker_sheet.dart';
import '../folder_detail/providers/slides_provider.dart';

/// Screen 2: Minimalist Direct-Capture Camera Overlay.
///
/// Captures lecture slides directly into `app_vault/subjects/sub_{id}/slides/`
/// without exposing photos to the phone's main gallery.
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  CameraController? _controller;
  bool _initializing = true;
  String? _cameraError;
  bool _flashOn = false;
  bool _burstMode = false;
  bool _capturing = false;
  int _sessionSnapCount = 0;
  File? _lastSnappedFile;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() {
          _initializing = false;
          _cameraError = 'No camera detected on this device.';
        });
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _initializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _cameraError = 'Camera permission or hardware unavailable: $e';
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    if (_controller == null) return;
    HapticFeedback.selectionClick();
    final next = !_flashOn;
    await _controller!.setFlashMode(next ? FlashMode.torch : FlashMode.off);
    setState(() => _flashOn = next);
  }

  Future<void> _captureSlide() async {
    if (_controller == null || !_controller!.value.isInitialized || _capturing) {
      return;
    }

    final subjectId = ref.read(selectedSubjectIdProvider);
    if (subjectId == null) {
      await SubjectPickerSheet.show(context);
      return;
    }

    setState(() => _capturing = true);
    HapticFeedback.mediumImpact();

    try {
      final xFile = await _controller!.takePicture();
      final photoFile = File(xFile.path);
      await ref
          .read(slidesBySubjectProvider(subjectId).notifier)
          .addCapturedSlide(photoFile);

      if (!mounted) return;
      setState(() {
        _lastSnappedFile = photoFile;
        _sessionSnapCount += 1;
        _capturing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _capturing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Capture failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? [];
    final selectedId = ref.watch(selectedSubjectIdProvider);
    final activeSubject = subjects.isEmpty
        ? null
        : subjects.firstWhere(
            (s) => s.id == selectedId,
            orElse: () => subjects.first,
          );

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Live Viewfinder or Graceful Fallback
          if (_initializing)
            const Center(
              child: CircularProgressIndicator(color: AppColors.indigo),
            )
          else if (_cameraError != null || _controller == null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_rounded,
                      color: AppColors.darkTextMuted,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _cameraError ?? 'Camera unavailable',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            )
          else
            CameraPreview(_controller!),

          // Top Floating Bar: Subject Pill + Close button
          Positioned(
            top: MediaQuery.paddingOf(context).top + 14,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _GlassCircleButton(
                  icon: Icons.close_rounded,
                  onTap: () => context.pop(),
                ),
                SpringTactile(
                  onTap: () => SubjectPickerSheet.show(
                    context,
                    activeSubjectId: activeSubject?.id,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.frostedGlassDark,
                      borderRadius:
                          BorderRadius.circular(AppTheme.pillRadius),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: activeSubject != null
                                ? AppColors.fromHex(activeSubject.colorHex)
                                : AppColors.indigo,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          activeSubject?.name ?? 'Choose Subject',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Colors.white70,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 42), // Balances close button
              ],
            ),
          ),

          // Right-Edge Minimalist Toggles
          Positioned(
            right: 16,
            top: MediaQuery.sizeOf(context).height * 0.34,
            child: Column(
              children: [
                _GlassCircleButton(
                  icon: _flashOn
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                  active: _flashOn,
                  onTap: _toggleFlash,
                ),
                const SizedBox(height: 12),
                _GlassCircleButton(
                  icon: Icons.crop_free_rounded,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Auto-Crop Straightener unlocks in Phase 2'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _GlassCircleButton(
                  icon: Icons.burst_mode_rounded,
                  active: _burstMode,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _burstMode = !_burstMode);
                  },
                ),
              ],
            ),
          ),

          // Bottom Controls: Last Thumbnail + Shutter + Done/View Folder
          Positioned(
            left: 24,
            right: 24,
            bottom: MediaQuery.paddingOf(context).bottom + 26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Bottom-left: Last Snapped Thumbnail + Burst Counter
                SizedBox(
                  width: 54,
                  height: 54,
                  child: _lastSnappedFile == null
                      ? const SizedBox.shrink()
                      : Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(
                                _lastSnappedFile!,
                                width: 52,
                                height: 52,
                                fit: BoxFit.cover,
                              ),
                            )
                                .animate(key: ValueKey(_sessionSnapCount))
                                .scale(
                                  begin: const Offset(0.8, 0.8),
                                  end: const Offset(1, 1),
                                  duration: 220.ms,
                                  curve: Curves.easeOutBack,
                                ),
                            Positioned(
                              top: -6,
                              right: -6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.indigo,
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.pillRadius,
                                  ),
                                ),
                                child: Text(
                                  '$_sessionSnapCount',
                                  style: AppTypography.tabular(
                                    const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),

                // Centered Circular Shutter Ring
                SpringTactile(
                  onTap: _captureSlide,
                  child: Container(
                    width: 76,
                    height: 76,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3.5),
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _capturing ? AppColors.indigo : Colors.white,
                      ),
                    ),
                  ),
                ),

                // Bottom-right: Done / View Folder
                SpringTactile(
                  onTap: () {
                    if (activeSubject?.id != null) {
                      context.pushReplacement('/folder/${activeSubject!.id}');
                    } else {
                      context.pop();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.frostedGlassDark,
                      borderRadius:
                          BorderRadius.circular(AppTheme.pillRadius),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: const Text(
                      'Folder',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return SpringTactile(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: active ? AppColors.indigo : AppColors.frostedGlassDark,
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.16),
          ),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
