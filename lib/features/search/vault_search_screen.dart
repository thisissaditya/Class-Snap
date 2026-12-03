import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/database/db_helper.dart';
import '../../core/database/models/slide_item.dart';
import '../../core/database/models/subject.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_states.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/bento_surface.dart';
import '../dashboard/providers/subjects_provider.dart';
import '../folder_detail/providers/slides_provider.dart';

/// Phase 2: Instant Offline FTS5 Search across captured slides (`topic_label`,
/// ML Kit `ocr_text`, and `note_text`).
class VaultSearchScreen extends ConsumerStatefulWidget {
  const VaultSearchScreen({super.key});

  @override
  ConsumerState<VaultSearchScreen> createState() => _VaultSearchScreenState();
}

class _VaultSearchScreenState extends ConsumerState<VaultSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  int? _subjectFilterId;
  bool _searching = false;
  List<SlideItem> _results = const [];
  String _lastQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    setState(() {
      _lastQuery = trimmed;
    });
    if (trimmed.isEmpty) {
      setState(() => _results = const []);
      return;
    }

    setState(() => _searching = true);
    try {
      if (kIsWeb) {
        final subjects = ref.read(subjectsProvider).valueOrNull ?? const [];
        final targetSubjects = _subjectFilterId != null
            ? subjects.where((s) => s.id == _subjectFilterId)
            : subjects;
        final lower = trimmed.toLowerCase();
        final matches = <SlideItem>[];
        for (final s in targetSubjects) {
          if (s.id == null) continue;
          final slides = await ref.read(slidesBySubjectProvider(s.id!).future);
          for (final sl in slides) {
            final hay = '${sl.topicLabel} ${sl.ocrText} ${sl.noteText}'.toLowerCase();
            if (hay.contains(lower)) {
              matches.add(sl);
            }
          }
        }
        if (mounted) setState(() => _results = matches);
        return;
      }

      final ftsMatches = await DbHelper.instance.searchSlidesFts(
        trimmed,
        subjectId: _subjectFilterId,
      );
      if (mounted) setState(() => _results = ftsMatches);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () => context.pop(),
        ),
        title: const Text('Instant FTS5 Search'),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: _runSearch,
                  onSubmitted: _runSearch,
                  decoration: InputDecoration(
                    hintText: 'Search slide topics, OCR text, or study notes...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _lastQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              _runSearch('');
                            },
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    _SubjectFilterChip(
                      label: 'All Subjects',
                      accent: AppColors.indigo,
                      selected: _subjectFilterId == null,
                      surface: surface,
                      border: border,
                      muted: muted,
                      onTap: () {
                        setState(() => _subjectFilterId = null);
                        _runSearch(_searchController.text);
                      },
                    ),
                    const SizedBox(width: 8),
                    for (final s in subjects)
                      if (s.id != null) ...[
                        _SubjectFilterChip(
                          label: s.name,
                          accent: AppColors.fromHex(s.colorHex),
                          selected: _subjectFilterId == s.id,
                          surface: surface,
                          border: border,
                          muted: muted,
                          onTap: () {
                            setState(() => _subjectFilterId = s.id);
                            _runSearch(_searchController.text);
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _searching
                    ? const BentoListSkeleton(count: 3)
                    : _lastQuery.isEmpty
                        ? const StateFeedbackCard(
                            icon: Icons.manage_search_rounded,
                            accent: AppColors.indigo,
                            title: 'Search Your Slide Vault',
                            subtitle:
                                'Type any keyword from your lecture slide topics, on-device ML Kit OCR text, or sticky notes. Runs 100% offline via SQLite FTS5.',
                          )
                        : _results.isEmpty
                            ? StateFeedbackCard(
                                icon: Icons.search_off_rounded,
                                accent: AppColors.amber,
                                title: 'No matching slides',
                                subtitle:
                                    'No slides matched "$_lastQuery". Try a shorter keyword or clear the subject filter.',
                              )
                            : ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 4, 20, 28),
                                itemCount: _results.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, idx) {
                                  final slide = _results[idx];
                                  final subj = subjects.cast<Subject?>().firstWhere(
                                        (s) => s?.id == slide.subjectId,
                                        orElse: () => null,
                                      );
                                  final accent = subj != null
                                      ? AppColors.fromHex(subj.colorHex)
                                      : AppColors.indigo;

                                  return SpringTactile(
                                    onTap: () => context.push(
                                      '/folder/${slide.subjectId}',
                                    ),
                                    hoverLift: -1.5,
                                    focusBorderRadius: AppTheme.innerTileRadius,
                                    child: BentoGlowCard(
                                      accent: accent,
                                      borderRadius: AppTheme.innerTileRadius,
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: accent.withValues(
                                                    alpha: 0.16,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    AppTheme.pillRadius,
                                                  ),
                                                ),
                                                child: Text(
                                                  subj?.name ?? 'Subject',
                                                  style: TextStyle(
                                                    color: accent,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              const Spacer(),
                                              Text(
                                                slide.revisionStatus.label,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            slide.topicLabel.isEmpty
                                                ? 'Lecture Slide'
                                                : slide.topicLabel,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          if (slide.noteText.isNotEmpty ||
                                              slide.ocrText.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              slide.noteText.isNotEmpty
                                                  ? slide.noteText
                                                  : slide.ocrText,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubjectFilterChip extends StatelessWidget {
  const _SubjectFilterChip({
    required this.label,
    required this.accent,
    required this.selected,
    required this.surface,
    required this.border,
    required this.muted,
    required this.onTap,
  });

  final String label;
  final Color accent;
  final bool selected;
  final Color surface;
  final Color border;
  final Color muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpringTactile(
      onTap: onTap,
      focusBorderRadius: AppTheme.pillRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.16) : surface,
          borderRadius: BorderRadius.circular(AppTheme.pillRadius),
          border: Border.all(color: selected ? accent : border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : muted,
          ),
        ),
      ),
    );
  }
}
