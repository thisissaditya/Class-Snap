import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/models/note_item.dart';
import '../../../core/database/models/slide_item.dart';
import '../../../core/database/models/subject.dart';
import '../../../core/database/models/timetable_slot.dart';
import '../../../core/permissions/permissions_sheet.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/updates/app_update_service.dart';
import '../../../core/updates/app_update_sheet.dart';
import '../../assistant/providers/assistant_provider.dart';
import '../../assistant/services/rag_engine.dart';
import '../../dashboard/providers/subjects_provider.dart';
import '../../folder_detail/providers/slides_provider.dart';
import '../../timetable/providers/timetable_provider.dart';
import '../services/pdf_export_service.dart';
import '../services/zip_backup_service.dart';

enum _BusyAction { none, exportPdf, exportZip, restoreZip }

/// Modal sheet for Phase 3 Portability:
/// - 1-Tap Subject Notes & Slides-to-PDF Export
/// - Hardened Local Vault Backup (.zip, zero secrets)
/// - Atomic ZIP Restore (Zip-Slip, Zip-Bomb, and schema-verified)
class PortabilitySheet extends ConsumerStatefulWidget {
  const PortabilitySheet({super.key, this.initialSubjectId});

  final int? initialSubjectId;

  static Future<void> show(
    BuildContext context, {
    int? initialSubjectId,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppTheme.sheetRadius),
        ),
        side: BorderSide(color: border),
      ),
      builder: (_) => PortabilitySheet(initialSubjectId: initialSubjectId),
    );
  }

  @override
  ConsumerState<PortabilitySheet> createState() => _PortabilitySheetState();
}

class _PortabilitySheetState extends ConsumerState<PortabilitySheet> {
  _BusyAction _busy = _BusyAction.none;
  int? _selectedSubjectId;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _selectedSubjectId = widget.initialSubjectId;
  }

  Future<Map<String, dynamic>> _buildWebDatabaseSnapshot() async {
    final subjects = ref.read(subjectsProvider).valueOrNull ?? const <Subject>[];
    final timetable = ref.read(timetableProvider).valueOrNull ?? const [];

    final subjectRows = <Map<String, dynamic>>[];
    final slideRows = <Map<String, dynamic>>[];
    final noteRows = <Map<String, dynamic>>[];
    final chunkRows = <Map<String, dynamic>>[];
    final chatRows = <Map<String, dynamic>>[];
    var nextChunkId = 1;
    var nextChatId = 1;

    for (final s in subjects) {
      if (s.id == null) continue;
      subjectRows.add(s.toMap().map((k, v) => MapEntry(k, v)));

      final slides = await ref.read(slidesBySubjectProvider(s.id!).future);
      for (final slide in slides) {
        if (slide.id == null) continue;
        slideRows.add(slide.toMap().map((k, v) => MapEntry(k, v)));
      }

      final notes = await ref.read(notesBySubjectProvider(s.id!).future);
      for (final note in notes) {
        if (note.id == null) continue;
        noteRows.add(<String, dynamic>{
          'id': note.id,
          ...note.toMap(),
        });
        final parts = RagEngine.chunkText(note.content);
        for (var idx = 0; idx < parts.length; idx++) {
          chunkRows.add(<String, dynamic>{
            'id': nextChunkId++,
            'note_id': note.id,
            'subject_id': s.id,
            'chunk_index': idx,
            'page_number': 1,
            'content': parts[idx],
          });
        }
      }

      final chats = await ref.read(chatHistoryProvider(s.id!).future);
      for (final msg in chats) {
        chatRows.add(<String, dynamic>{
          'id': msg.id ?? nextChatId++,
          ...msg.toMap(),
        });
      }
    }

    final timetableRows = timetable
        .where((slot) => slot.id != null)
        .map((slot) => <String, dynamic>{
              'id': slot.id,
              ...slot.toInsertMap(),
            })
        .toList();

    return {
      'subjects': subjectRows,
      'timetable': timetableRows,
      'slides': slideRows,
      'notes': noteRows,
      'note_chunks': chunkRows,
      'chat_messages': chatRows,
    };
  }

  Future<void> _applyWebRestorePackage(DecodedBackupPackage package) async {
    final rawSubjects = package.database['subjects'] ?? const [];
    final rawSlides = package.database['slides'] ?? const [];
    final rawNotes = package.database['notes'] ?? const [];
    final rawChunks = package.database['note_chunks'] ?? const [];
    final rawChats = package.database['chat_messages'] ?? const [];
    final rawTimetable = package.database['timetable'] ?? const [];

    final slidesBySubject = <int, List<SlideItem>>{};
    for (final row in rawSlides) {
      final slide = SlideItem.fromMap(row);
      slidesBySubject.putIfAbsent(slide.subjectId, () => []).add(slide);
    }

    final noteTitles = <int, String>{};
    final noteSourceTypes = <int, NoteSourceType>{};
    final notesBySubject = <int, List<NoteItem>>{};
    for (final row in rawNotes) {
      final note = NoteItem.fromMap(row);
      if (note.id != null) {
        noteTitles[note.id!] = note.title;
        noteSourceTypes[note.id!] = note.sourceType;
      }
      notesBySubject.putIfAbsent(note.subjectId, () => []).add(note);
    }

    final chunksBySubject = <int, List<NoteChunk>>{};
    for (final row in rawChunks) {
      final enriched = Map<String, Object?>.from(row);
      final noteId = row['note_id'] as int;
      enriched['note_title'] = noteTitles[noteId] ?? 'Course Note';
      enriched['source_type'] =
          (noteSourceTypes[noteId] ?? NoteSourceType.text).code;
      final chunk = NoteChunk.fromMap(enriched);
      chunksBySubject.putIfAbsent(chunk.subjectId, () => []).add(chunk);
    }

    final chatsBySubject = <int, List<ChatMessage>>{};
    for (final row in rawChats) {
      final msg = ChatMessage.fromMap(row);
      chatsBySubject.putIfAbsent(msg.subjectId, () => []).add(msg);
    }

    final subjects = rawSubjects.map((row) {
      final base = Subject.fromMap(row);
      final subSlides = slidesBySubject[base.id] ?? const <SlideItem>[];
      final mastered = subSlides
          .where((s) => s.revisionStatus == RevisionStatus.mastered)
          .length;
      return base.copyWith(
        slideCount: subSlides.length,
        masteredCount: mastered,
      );
    }).toList();

    final slots = rawTimetable.map(TimetableSlot.fromMap).toList();

    ref.read(subjectsProvider.notifier).replaceWebSubjects(subjects);
    ref.read(timetableProvider.notifier).replaceWebSlots(slots);

    for (final sub in subjects) {
      final sid = sub.id;
      if (sid == null) continue;
      final subSlides = slidesBySubject[sid] ?? const <SlideItem>[];
      final subNotes = notesBySubject[sid] ?? const <NoteItem>[];
      var subChunks = chunksBySubject[sid] ?? const <NoteChunk>[];
      if (subChunks.isEmpty && subNotes.isNotEmpty) {
        subChunks = [
          for (final note in subNotes)
            for (final entry in RagEngine.chunkText(note.content).asMap().entries)
              NoteChunk(
                id: (note.id ?? 0) * 100 + entry.key + 1,
                noteId: note.id ?? 0,
                subjectId: sid,
                noteTitle: note.title,
                sourceType: note.sourceType,
                chunkIndex: entry.key,
                content: entry.value,
              ),
        ];
      }
      ref.read(slidesBySubjectProvider(sid).notifier).replaceWebSlides(subSlides);
      ref
          .read(notesBySubjectProvider(sid).notifier)
          .replaceWebNotesAndChunks(subNotes, subChunks);
      ref
          .read(chatHistoryProvider(sid).notifier)
          .replaceWebMessages(chatsBySubject[sid] ?? const []);
    }
  }

  Future<void> _exportSubjectPdf(Subject? subject) async {
    if (_busy != _BusyAction.none || subject?.id == null) return;
    setState(() {
      _busy = _BusyAction.exportPdf;
      _statusMessage = null;
      _statusIsError = false;
    });
    HapticFeedback.selectionClick();

    try {
      final slides = await ref.read(slidesBySubjectProvider(subject!.id!).future);
      List<NoteItem> notes = const [];
      try {
        notes = await ref.read(notesBySubjectProvider(subject.id!).future);
      } catch (_) {
        notes = const [];
      }

      if (slides.isEmpty && notes.isEmpty) {
        if (!mounted) return;
        setState(() {
          _busy = _BusyAction.none;
          _statusMessage =
              'No slides or notes found in "${subject.name}" yet.';
          _statusIsError = true;
        });
        return;
      }

      final bytes = await PdfExportService.buildSubjectPdfBytes(
        subject: subject,
        slides: slides,
        notes: notes,
      );
      final fileName = PdfExportService.sanitizeFileName(
        '${subject.name}_notes',
        extension: 'pdf',
      );
      final savedUri = await PdfExportService.saveExportBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: 'application/pdf',
        dialogTitle: 'Export Subject Notes (.pdf)',
      );
      if (!mounted) return;
      setState(() {
        _busy = _BusyAction.none;
        _statusIsError = false;
        _statusMessage = savedUri == null
            ? 'PDF export canceled.'
            : 'Saved $fileName (${(bytes.length / 1024).toStringAsFixed(0)} KB).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = _BusyAction.none;
        _statusIsError = true;
        _statusMessage = 'PDF export failed: $e';
      });
    }
  }

  Future<void> _exportZipBackup() async {
    if (_busy != _BusyAction.none) return;
    setState(() {
      _busy = _BusyAction.exportZip;
      _statusMessage = null;
      _statusIsError = false;
    });
    HapticFeedback.mediumImpact();

    try {
      final res = await ZipBackupService.exportVaultZip(
        webDatabaseBuilder: kIsWeb ? _buildWebDatabaseSnapshot : null,
      );
      if (!mounted) return;
      setState(() {
        _busy = _BusyAction.none;
        _statusIsError = false;
        _statusMessage = res.savedUri == null
            ? 'Backup export canceled.'
            : 'Vault ZIP exported (${(res.zipBytesLength / 1024).toStringAsFixed(0)} KB · ${res.assetCount} local files). BYOK keys excluded.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = _BusyAction.none;
        _statusIsError = true;
        _statusMessage = 'Backup export failed: $e';
      });
    }
  }

  Future<void> _confirmAndRestoreZip() async {
    if (_busy != _BusyAction.none) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Local Vault Backup?'),
        content: const Text(
          'Replacing your vault loads subjects, slides, timetable, and notes from the selected .zip archive.\n\n'
          'Security checks (Zip-Slip, Zip-Bomb, and schema integrity) run first before changing existing local data. Your BYOK keys remain untouched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Select .zip & Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = _BusyAction.restoreZip;
      _statusMessage = null;
      _statusIsError = false;
    });
    HapticFeedback.mediumImpact();

    try {
      final package = await ZipBackupService.pickAndRestoreVaultZip(
        onWebPreviewRestore: kIsWeb ? _applyWebRestorePackage : null,
      );
      if (!mounted) return;
      if (package == null) {
        setState(() {
          _busy = _BusyAction.none;
          _statusMessage = 'Restore canceled.';
          _statusIsError = false;
        });
        return;
      }

      if (!kIsWeb) {
        ref.invalidate(subjectsProvider);
        ref.invalidate(timetableProvider);
        ref.invalidate(slidesBySubjectProvider);
        ref.invalidate(notesBySubjectProvider);
      }

      setState(() {
        _busy = _BusyAction.none;
        _statusIsError = false;
        _statusMessage =
            'Restored ${package.subjectCount} subjects, ${package.slideCount} slides, ${package.noteCount} notes (${package.vaultFileCount} files).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = _BusyAction.none;
        _statusIsError = true;
        _statusMessage = 'Restore blocked: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final elev = isDark ? AppColors.darkSurfaceElevated : AppColors.lightCanvas;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final muted =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const <Subject>[];
    final Subject? targetSubject = subjects.isEmpty
        ? null
        : subjects.firstWhere(
            (s) => s.id == _selectedSubjectId,
            orElse: () => subjects.first,
          );

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.mint.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: AppColors.mint.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Icon(
                    Icons.inventory_2_rounded,
                    color: AppColors.mint,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Portability & Offline Backup',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        'Zero cloud · Hardened ZIP · Notes-to-PDF',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Security callout pill
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: elev,
                borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_user_rounded,
                    size: 16,
                    color: AppColors.mint,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'BYOK API keys stay in Android Keystore / iOS Keychain and are never exported.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: muted),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Card 1: 1-Tap Notes & Slides-to-PDF Export
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: elev,
                borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: AppColors.amber,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '1-Tap Notes & Slides to PDF',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                color: primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (subjects.isNotEmpty)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final dropdown = DropdownButtonFormField<int>(
                          initialValue: targetSubject?.id,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: subjects
                              .where((s) => s.id != null)
                              .map(
                                (s) => DropdownMenuItem<int>(
                                  value: s.id,
                                  child: Text(
                                    s.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: _busy == _BusyAction.none
                              ? (id) => setState(() => _selectedSubjectId = id)
                              : null,
                        );
                        final exportBtn = FilledButton.icon(
                          onPressed: _busy == _BusyAction.none
                              ? () => _exportSubjectPdf(targetSubject)
                              : null,
                          icon: _busy == _BusyAction.exportPdf
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.download_rounded, size: 17),
                          label: const Text('Export PDF'),
                        );

                        if (constraints.maxWidth < 400) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              dropdown,
                              const SizedBox(height: 10),
                              exportBtn,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: dropdown),
                            const SizedBox(width: 10),
                            exportBtn,
                          ],
                        );
                      },
                    )
                  else
                    Text(
                      'Create a subject and snap slides first to generate a study PDF.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Card 2: Offline ZIP Backup & Atomic Restore
            Row(
              children: [
                Expanded(
                  child: _PortabilityActionCard(
                    title: 'Export Vault (.zip)',
                    subtitle: 'Slides, notes & DB',
                    icon: Icons.archive_rounded,
                    accent: AppColors.mint,
                    busy: _busy == _BusyAction.exportZip,
                    disabled: _busy != _BusyAction.none,
                    onTap: _exportZipBackup,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PortabilityActionCard(
                    title: 'Restore (.zip)',
                    subtitle: 'Zip-Slip verified',
                    icon: Icons.unarchive_rounded,
                    accent: AppColors.indigo,
                    busy: _busy == _BusyAction.restoreZip,
                    disabled: _busy != _BusyAction.none,
                    onTap: _confirmAndRestoreZip,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Card 3: App Version & GitHub Releases Update Checker
            InkWell(
              borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
              onTap: _busy == _BusyAction.none
                  ? () => AppUpdateSheet.show(context)
                  : null,
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: elev,
                  borderRadius:
                      BorderRadius.circular(AppTheme.innerTileRadius),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.system_update_rounded,
                      size: 18,
                      color: AppColors.cyan,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Check App Updates (v${AppUpdateService.currentVersion})',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(color: primary),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: muted,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
              onTap: _busy == _BusyAction.none
                  ? () => PermissionsSheet.show(context)
                  : null,
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: elev,
                  borderRadius:
                      BorderRadius.circular(AppTheme.innerTileRadius),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user_rounded,
                      size: 18,
                      color: AppColors.indigo,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Device Permissions (Camera, Mic, Storage, Alerts)',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(color: primary),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: muted,
                    ),
                  ],
                ),
              ),
            ),

            if (_statusMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_statusIsError ? AppColors.coral : AppColors.mint)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
                  border: Border.all(
                    color: (_statusIsError ? AppColors.coral : AppColors.mint)
                        .withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  _statusMessage!,
                  style: AppTypography.tabular(
                    Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _statusIsError
                              ? AppColors.coral
                              : AppColors.mint,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PortabilityActionCard extends StatelessWidget {
  const _PortabilityActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.busy,
    required this.disabled,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final bool busy;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final elev = isDark ? AppColors.darkSurfaceElevated : AppColors.lightCanvas;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return SpringTactile(
      onTap: disabled ? null : onTap,
      focusBorderRadius: AppTheme.innerTileRadius,
      child: AnimatedOpacity(
        duration: AppMotion.hoverTransition,
        opacity: disabled && !busy ? 0.55 : 1.0,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: elev,
            borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: busy
                        ? Padding(
                            padding: const EdgeInsets.all(7),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: accent,
                            ),
                          )
                        : Icon(icon, color: accent, size: 17),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: accent.withValues(alpha: 0.8),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
