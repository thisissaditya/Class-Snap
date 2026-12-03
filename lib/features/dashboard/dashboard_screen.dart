import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:go_router/go_router.dart';
import '../../app.dart';
import '../../core/database/models/subject.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/bento_surface.dart';
import '../assistant/widgets/byok_settings_sheet.dart';
import 'providers/subjects_provider.dart';
import 'widgets/bento_subject_card.dart';
import 'widgets/subject_picker_sheet.dart';

/// Screen 1: Deep Midnight Bento Subject Dashboard (Home).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectsAsync = ref.watch(subjectsProvider);
    final selectedId = ref.watch(selectedSubjectIdProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final iconColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    final subjectsList = subjectsAsync.valueOrNull ?? [];
    final Subject? activeSubject = subjectsList.isEmpty
        ? null
        : subjectsList.firstWhere(
            (s) => s.id == selectedId,
            orElse: () => subjectsList.first,
          );
    final activeAccent = activeSubject != null
        ? AppColors.fromHex(activeSubject.colorHex)
        : AppColors.indigo;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // Dual-Orb Ambient Mesh Glow (tuned subtly for Deep Midnight)
            Positioned(
              top: -110,
              right: -80,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 450),
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        activeAccent.withValues(alpha: isDark ? 0.14 : 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 60,
              left: -100,
              child: IgnorePointer(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.cyan.withValues(alpha: isDark ? 0.09 : 0.05),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                // Top Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Class Snap',
                                style: Theme.of(context).textTheme.displayMedium,
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: AppColors.mint,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Offline vault · On-device RAG',
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )
                            .animate()
                            .fadeIn(duration: 300.ms)
                            .slideX(begin: -0.03, end: 0, duration: 300.ms),
                        _HeaderIconButton(
                          icon: isDark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                          tooltip: isDark
                              ? 'Switch to Light Mode'
                              : 'Switch to Dark Mode',
                          animatedKey: ValueKey(isDark),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref.read(themeModeProvider.notifier).state =
                                isDark ? ThemeMode.light : ThemeMode.dark;
                          },
                        ),
                        const SizedBox(width: 8),
                        _HeaderIconButton(
                          icon: Icons.auto_awesome_rounded,
                          accent: AppColors.cyan,
                          tooltip: 'Campus Notes Assistant (RAG)',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            if (activeSubject?.id != null) {
                              context.push('/assistant/${activeSubject!.id}');
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        _HeaderIconButton(
                          icon: Icons.key_rounded,
                          tooltip: 'AI & Privacy (₹0 BYOK)',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ByokSettingsSheet.show(context);
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // Active Class Quick-Snap & Ask Banner
                if (activeSubject != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      child: SpringTactile(
                        onTap: () => context.push('/camera'),
                        child: BentoGlowCard(
                          accent: activeAccent,
                          borderRadius: AppTheme.pillRadius,
                          glowIntensity: isDark ? 0.14 : 0.08,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: const BoxDecoration(
                                  color: AppColors.mint,
                                  shape: BoxShape.circle,
                                ),
                              )
                                  .animate(
                                    onPlay: (c) => c.repeat(reverse: true),
                                  )
                                  .scale(
                                    begin: const Offset(0.8, 0.8),
                                    end: const Offset(1.28, 1.28),
                                    duration: 950.ms,
                                  ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Quick Snap · ${activeSubject.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(fontSize: 13.5),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: activeAccent.withValues(alpha: 0.16),
                                  borderRadius:
                                      BorderRadius.circular(AppTheme.pillRadius),
                                ),
                                child: Text(
                                  'Camera',
                                  style: TextStyle(
                                    color: activeAccent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                          .animate()
                          .fadeIn(delay: 60.ms, duration: 300.ms)
                          .slideY(begin: 0.05, end: 0),
                    ),
                  ),

                // Asymmetric 2-Column Bento Grid
                subjectsAsync.when(
                  loading: () => const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => SliverFillRemaining(
                    child: Center(child: Text('Database error: $e')),
                  ),
                  data: (subjects) {
                    if (subjects.isEmpty) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyDashboardState(
                          onCreateFirst: () => SubjectPickerSheet.show(context),
                        ),
                      );
                    }

                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                      sliver: SliverMasonryGrid.count(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childCount: subjects.length,
                        itemBuilder: (context, index) {
                          final subject = subjects[index];
                          return BentoSubjectCard(
                            subject: subject,
                            index: index,
                            onTap: () {
                              ref
                                  .read(selectedSubjectIdProvider.notifier)
                                  .state = subject.id;
                              context.push('/folder/${subject.id}');
                            },
                            onLongPress: () =>
                                _showSubjectActions(context, ref, subject),
                          );
                        },
                      ),
                    );
                  },
                ),
              ],
            ),

            // Arc-Style Frosted Glass Floating Pill Dock
            Positioned(
              left: 0,
              right: 0,
              bottom: 18,
              child: Center(
                child: FrostedGlassPill(
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SpringTactile(
                        onTap: () async {
                          final subjects =
                              ref.read(subjectsProvider).valueOrNull ?? [];
                          if (subjects.isEmpty) {
                            final created =
                                await SubjectPickerSheet.show(context);
                            if (created != null && context.mounted) {
                              context.push('/camera');
                            }
                            return;
                          }
                          if (context.mounted) context.push('/camera');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                AppColors.indigo,
                                Color(0xFF4F46E5),
                              ],
                            ),
                            borderRadius:
                                BorderRadius.circular(AppTheme.pillRadius),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                              width: 1,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.white,
                                size: 19,
                              ),
                              SizedBox(width: 9),
                              Text(
                                'Snap Slide',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (activeSubject != null && activeSubject.id != null) ...[
                        SpringTactile(
                          onTap: () =>
                              context.push('/assistant/${activeSubject.id}'),
                          child: Tooltip(
                            message: 'Ask ${activeSubject.name} Notes',
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.cyan.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.cyan.withValues(alpha: 0.35),
                                ),
                              ),
                              child: const Icon(
                                Icons.auto_awesome_rounded,
                                color: AppColors.cyan,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      SpringTactile(
                        onTap: () => SubjectPickerSheet.show(
                          context,
                          activeSubjectId: selectedId,
                        ),
                        child: Tooltip(
                          message: 'New or Switch Subject',
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: border),
                            ),
                            child: Icon(
                              Icons.add_rounded,
                              color: iconColor,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 380.ms).slideY(
                      begin: 0.25,
                      end: 0,
                      duration: 380.ms,
                      curve: Curves.easeOutCubic,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSubjectActions(
    BuildContext context,
    WidgetRef ref,
    Subject subject,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: bg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppTheme.sheetRadius),
        ),
        side: BorderSide(color: border),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_rounded),
                  title: const Text('Rename Subject'),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showRenameDialog(context, ref, subject);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.coral,
                  ),
                  title: const Text(
                    'Delete Subject & Slides',
                    style: TextStyle(color: AppColors.coral),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    if (subject.id != null) {
                      await ref
                          .read(subjectsProvider.notifier)
                          .deleteSubject(subject.id!);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showRenameDialog(
    BuildContext context,
    WidgetRef ref,
    Subject subject,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final controller = TextEditingController(text: subject.name);

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          side: BorderSide(color: border),
        ),
        title: const Text('Rename Subject'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Subject name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              ref
                  .read(subjectsProvider.notifier)
                  .renameSubject(subject, controller.text);
              Navigator.pop(dialogCtx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.accent,
    this.animatedKey,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? accent;
  final Key? animatedKey;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = accent;
    final iconWidget = Icon(
      icon,
      key: animatedKey,
      size: 20,
      color: tint,
    );

    return SpringTactile(
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: tint != null
                ? tint.withValues(alpha: isDark ? 0.14 : 0.10)
                : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
            borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
            border: Border.all(
              color: tint != null
                  ? tint.withValues(alpha: 0.36)
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
          ),
          child: animatedKey == null
              ? iconWidget
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  transitionBuilder: (child, anim) => RotationTransition(
                    turns: Tween<double>(begin: 0.75, end: 1.0).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: iconWidget,
                ),
        ),
      ),
    );
  }
}

class _EmptyDashboardState extends StatelessWidget {
  const _EmptyDashboardState({required this.onCreateFirst});

  final VoidCallback onCreateFirst;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: AppColors.indigo.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.indigo.withValues(alpha: 0.35),
              ),
            ),
            child: const Icon(
              Icons.camera_enhance_rounded,
              color: AppColors.indigo,
              size: 32,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Your lecture vault is empty',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Create a subject folder and snap slides straight into private offline storage—zero gallery clutter.',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          SpringTactile(
            onTap: onCreateFirst,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.indigo,
                borderRadius: BorderRadius.circular(AppTheme.pillRadius),
              ),
              child: const Text(
                '+ Create First Subject',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 360.ms);
  }
}
