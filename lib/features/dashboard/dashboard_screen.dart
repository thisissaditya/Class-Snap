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
import 'providers/subjects_provider.dart';
import 'widgets/bento_subject_card.dart';
import 'widgets/subject_picker_sheet.dart';

/// Screen 1: Bento-Grid Subject Dashboard (Home).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectsAsync = ref.watch(subjectsProvider);
    final selectedId = ref.watch(selectedSubjectIdProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // Subtle, restrained ambient glow (top-right) for depth
            Positioned(
              top: -90,
              right: -70,
              child: IgnorePointer(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.indigo.withValues(alpha: isDark ? 0.10 : 0.07),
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
                              const SizedBox(height: 2),
                              Text(
                                'Offline lecture vault',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        _HeaderIconButton(
                          icon: isDark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref.read(themeModeProvider.notifier).state =
                                isDark ? ThemeMode.light : ThemeMode.dark;
                          },
                        ),
                        const SizedBox(width: 8),
                        _HeaderIconButton(
                          icon: Icons.search_rounded,
                          tooltip: 'Offline OCR Search (Phase 2)',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Offline OCR Search unlocks in Phase 2',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 10),
                        _HeaderIconButton(
                          icon: Icons.calendar_today_rounded,
                          tooltip: 'Weekly Timetable (Phase 2)',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Timetable Auto-Matcher unlocks in Phase 2',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // Compact Active Class / Quick-Snap Banner
                SliverToBoxAdapter(
                  child: subjectsAsync.maybeWhen(
                    data: (subjects) {
                      if (subjects.isEmpty) return const SizedBox.shrink();
                      final active = subjects.firstWhere(
                        (s) => s.id == selectedId,
                        orElse: () => subjects.first,
                      );
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                        child: SpringTactile(
                          onTap: () => context.push('/camera'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.pillRadius),
                              border: Border.all(color: border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.mint,
                                    shape: BoxShape.circle,
                                  ),
                                )
                                    .animate(
                                      onPlay: (c) => c.repeat(reverse: true),
                                    )
                                    .scale(
                                      begin: const Offset(0.85, 0.85),
                                      end: const Offset(1.25, 1.25),
                                      duration: 900.ms,
                                    ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Quick Snap: ${active.name} • Tap to capture',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(fontSize: 13),
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 13,
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.color,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    orElse: () => const SizedBox.shrink(),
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
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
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

            // Bottom Floating Action Bar ("Snap Slide" + "+")
            Positioned(
              left: 0,
              right: 0,
              bottom: 20,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SpringTactile(
                      onTap: () async {
                        final subjects =
                            ref.read(subjectsProvider).valueOrNull ?? [];
                        if (subjects.isEmpty) {
                          final created = await SubjectPickerSheet.show(context);
                          if (created != null && context.mounted) {
                            context.push('/camera');
                          }
                          return;
                        }
                        if (context.mounted) context.push('/camera');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.indigo,
                          borderRadius:
                              BorderRadius.circular(AppTheme.pillRadius),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                            width: 1,
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.camera_alt_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Snap Slide',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SpringTactile(
                      onTap: () => SubjectPickerSheet.show(
                        context,
                        activeSubjectId: selectedId,
                      ),
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: AppColors.darkSurface,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.darkBorder),
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: AppColors.darkTextPrimary,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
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
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.darkSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.sheetRadius),
        ),
        side: BorderSide(color: AppColors.darkBorder),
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
    final controller = TextEditingController(text: subject.name);
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          side: const BorderSide(color: AppColors.darkBorder),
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
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SpringTactile(
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Icon(icon, size: 20),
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
