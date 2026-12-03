import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/database/models/note_item.dart';
import '../../../core/database/models/subject.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../dashboard/providers/subjects_provider.dart';
import 'providers/assistant_provider.dart';
import 'services/byok_ai_service.dart';
import 'widgets/byok_settings_sheet.dart';

/// Phase 2: On-Device Campus Notes Assistant (RAG over chunked notes, slides & PDFs).
///
/// Features:
/// - Private per-subject Text-Note Library + PDF text import + Slide annotation bridge
/// - Subject-scoped BM25 retrieval (100% offline capable, ₹0)
/// - Deterministic No-Answer Gate + clickable Source Reference passages
/// - Persisted per-subject Chat History + optional encrypted BYOK AI synthesis
class NotesAssistantScreen extends ConsumerStatefulWidget {
  const NotesAssistantScreen({super.key, required this.subjectId});

  final int subjectId;

  @override
  ConsumerState<NotesAssistantScreen> createState() =>
      _NotesAssistantScreenState();
}

class _NotesAssistantScreenState extends ConsumerState<NotesAssistantScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();
  bool _sending = false;
  bool _importingPdf = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _queryController.dispose();
    _chatScrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScrollController.hasClients) {
        _chatScrollController.animateTo(
          _chatScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _sendQuery([String? preset]) async {
    final text = (preset ?? _queryController.text).trim();
    if (text.isEmpty || _sending) return;

    if (preset == null) _queryController.clear();
    HapticFeedback.selectionClick();
    setState(() => _sending = true);

    try {
      await ref
          .read(chatHistoryProvider(widget.subjectId).notifier)
          .askQuestion(text);
      _scrollToBottom();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _showNoteEditorSheet({NoteItem? existing}) async {
    final isEditing = existing != null;
    final isPdf = existing?.sourceType == NoteSourceType.pdf;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
        final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: border),
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isPdf
                        ? 'Extracted PDF Text'
                        : isEditing
                            ? 'Edit Course Note'
                            : 'New Course Note',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isPdf
                        ? 'Page-indexed locally (${existing!.pageCount} page(s)).'
                        : 'Automatically chunked & indexed locally for instant Q&A.',
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: titleCtrl,
                    readOnly: isPdf,
                    decoration: InputDecoration(
                      labelText: 'Note Title',
                      hintText: 'e.g. Unit 2 — Deadlock Prevention',
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppTheme.innerTileRadius),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: contentCtrl,
                    readOnly: isPdf,
                    minLines: 4,
                    maxLines: 10,
                    decoration: InputDecoration(
                      labelText: 'Content',
                      hintText:
                          'Paste or type lecture points, formulas, definitions...',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppTheme.innerTileRadius),
                      ),
                    ),
                  ),
                  if (!isPdf) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.indigo,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppTheme.pillRadius),
                          ),
                        ),
                        onPressed: () async {
                          if (contentCtrl.text.trim().isEmpty) return;
                          final notifier = ref.read(
                            notesBySubjectProvider(widget.subjectId).notifier,
                          );
                          if (isEditing) {
                            await notifier.updateTextNote(
                              existing,
                              title: titleCtrl.text,
                              content: contentCtrl.text,
                            );
                          } else {
                            await notifier.addTextNote(
                              title: titleCtrl.text,
                              content: contentCtrl.text,
                            );
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: Text(
                          isEditing
                              ? 'Update & Re-Index Note'
                              : 'Save & Index Note',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );

    titleCtrl.dispose();
    contentCtrl.dispose();
  }

  Future<void> _importPdf() async {
    if (_importingPdf) return;
    setState(() => _importingPdf = true);

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (files.isEmpty) return;

      final file = files.first;
      final bytes = await file.readAsBytes();

      await ref
          .read(notesBySubjectProvider(widget.subjectId).notifier)
          .importPdf(fileName: file.name, bytes: bytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Indexed PDF "${file.name}" locally!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF import failed: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _importingPdf = false);
    }
  }

  Future<void> _confirmClearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear chat history?'),
        content: const Text(
          'This removes all past Q&A messages for this subject while keeping your saved notes and PDFs.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.coral),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref
          .read(chatHistoryProvider(widget.subjectId).notifier)
          .clearHistory();
    }
  }

  void _showPassageInspector(SourceReference refItem) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
        final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: border),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.menu_book_rounded,
                    color: AppColors.cyan,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      refItem.noteTitle,
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.indigo.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                    ),
                    child: Text(
                      '${(refItem.score * 100).round()}% match',
                      style: AppTypography.tabular(
                        const TextStyle(
                          color: AppColors.indigo,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${refItem.sourceType.label} · ${refItem.locationLabel}',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceElevated
                      : Theme.of(ctx).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
                  border: Border.all(color: border),
                ),
                child: SelectableText(
                  refItem.excerpt,
                  style:
                      Theme.of(ctx).textTheme.bodyLarge?.copyWith(height: 1.5),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? [];
    final Subject? subject = subjects.cast<Subject?>().firstWhere(
          (s) => s?.id == widget.subjectId,
          orElse: () => null,
        );
    final accent = subject != null
        ? AppColors.fromHex(subject.colorHex)
        : AppColors.indigo;
    final settingsAsync = ref.watch(byokSettingsProvider);
    final providerLabel = settingsAsync.maybeWhen(
      data: (s) => s.provider == AiProviderType.localOnly
          ? 'Local RAG'
          : s.provider.name.toUpperCase(),
      orElse: () => 'Local RAG',
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${subject?.name ?? 'Subject'} Assistant',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          SpringTactile(
            onTap: () => ByokSettingsSheet.show(context),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.cyan.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                border:
                    Border.all(color: AppColors.cyan.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.key_rounded, size: 14, color: AppColors.cyan),
                  const SizedBox(width: 5),
                  Text(
                    providerLabel,
                    style: const TextStyle(
                      color: AppColors.cyan,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Clear Chat History',
            icon: const Icon(Icons.delete_sweep_outlined, size: 20),
            onPressed: () {
              HapticFeedback.selectionClick();
              _confirmClearHistory();
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: accent,
          labelColor: accent,
          tabs: const [
            Tab(
              icon: Icon(Icons.auto_awesome_rounded, size: 18),
              text: 'Ask Notes',
            ),
            Tab(
              icon: Icon(Icons.library_books_outlined, size: 18),
              text: 'Notes & PDFs',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAskTab(context, accent),
          _buildLibraryTab(context, accent),
        ],
      ),
    );
  }

  Widget _buildAskTab(BuildContext context, Color accent) {
    final chatAsync = ref.watch(chatHistoryProvider(widget.subjectId));
    final notes = ref.watch(notesBySubjectProvider(widget.subjectId)).valueOrNull ?? [];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    return Column(
      children: [
        Expanded(
          child: chatAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
            data: (messages) {
              if (messages.isEmpty) {
                final suggestions = <String>[
                  for (final n in notes.take(2)) 'Summarize ${n.title}',
                  'Who won the 2026 World Cup?',
                ];
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.verified_user_outlined,
                                  color: accent, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'Subject-Scoped On-Device RAG',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Searches this subject\'s private notes, imported PDFs, and slide annotations locally. '
                            'Shows verifiable supporting passages, and triggers a No-Answer Gate when topics aren\'t covered.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final s in suggestions)
                                _SuggestionChip(
                                  label: s,
                                  onTap: () => _sendQuery(s),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }

              return ListView.builder(
                controller: _chatScrollController,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final msg = messages[index];
                  final isUser = msg.role == ChatRole.user;

                  return Align(
                    alignment:
                        isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * 0.86,
                      ),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isUser ? accent.withValues(alpha: 0.18) : surface,
                        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                        border: Border.all(
                          color: msg.isNoAnswer
                              ? AppColors.amber.withValues(alpha: 0.55)
                              : isUser
                                  ? accent.withValues(alpha: 0.45)
                                  : border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (msg.isNoAnswer)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.info_outline_rounded,
                                    color: AppColors.amber,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'No-Answer Gate · Not in your notes',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(color: AppColors.amber),
                                  ),
                                ],
                              ),
                            ),
                          SelectableText(
                            msg.content,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          if (msg.citations.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Supporting Passages (tap to inspect):',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (var i = 0; i < msg.citations.length; i++)
                                  ActionChip(
                                    avatar: CircleAvatar(
                                      backgroundColor: accent,
                                      child: Text(
                                        '${i + 1}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    label: Text(
                                      '${msg.citations[i].noteTitle} · ${msg.citations[i].locationLabel}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onPressed: () =>
                                        _showPassageInspector(msg.citations[i]),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
            14,
            10,
            14,
            MediaQuery.paddingOf(context).bottom + 12,
          ),
          decoration: BoxDecoration(
            color: surface,
            border: Border(top: BorderSide(color: border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _queryController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendQuery(),
                  decoration: InputDecoration(
                    hintText: 'Ask about this subject\'s notes...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                      borderSide: BorderSide(color: border),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(13),
                ),
                onPressed: _sending ? null : () => _sendQuery(),
                child: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.arrow_upward_rounded, size: 20),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLibraryTab(BuildContext context, Color accent) {
    final notesAsync = ref.watch(notesBySubjectProvider(widget.subjectId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                    ),
                  ),
                  onPressed: () => _showNoteEditorSheet(),
                  icon: const Icon(Icons.note_add_outlined, size: 18),
                  label: const Text('Add Text Note'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.cyan,
                    side: BorderSide(
                      color: AppColors.cyan.withValues(alpha: 0.5),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                    ),
                  ),
                  onPressed: _importingPdf ? null : _importPdf,
                  icon: _importingPdf
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('Import PDF'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: notesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading notes: $e')),
            data: (notes) {
              if (notes.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(
                      'No private text notes or PDFs yet.\nAdd a note or import a lecture PDF above.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: notes.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final note = notes[index];
                  return SpringTactile(
                    onTap: () => _showNoteEditorSheet(existing: note),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius:
                            BorderRadius.circular(AppTheme.cardRadius),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                note.sourceType == NoteSourceType.pdf
                                    ? Icons.picture_as_pdf_rounded
                                    : Icons.article_outlined,
                                color: note.sourceType == NoteSourceType.pdf
                                    ? AppColors.coral
                                    : accent,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  note.title,
                                  style: Theme.of(context).textTheme.titleMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete note',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppColors.coral,
                                ),
                                onPressed: () => ref
                                    .read(
                                      notesBySubjectProvider(widget.subjectId)
                                          .notifier,
                                    )
                                    .deleteNote(note),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            note.content,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onPressed: onTap,
    );
  }
}
