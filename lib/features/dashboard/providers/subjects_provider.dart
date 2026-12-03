import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/db_helper.dart';
import '../../../core/database/models/subject.dart';
import '../../../core/storage/local_file_service.dart';
import '../../ocr/services/ocr_queue_service.dart';
import '../../timetable/providers/timetable_provider.dart';

/// Holds the currently selected subject ID for quick camera capture.
final selectedSubjectIdProvider = StateProvider<int?>((ref) => null);

/// Reactive provider for all subjects along with slide & mastered counts.
final subjectsProvider =
    AsyncNotifierProvider<SubjectsNotifier, List<Subject>>(
  SubjectsNotifier.new,
);

class SubjectsNotifier extends AsyncNotifier<List<Subject>> {
  final _db = DbHelper.instance;
  final _files = LocalFileService.instance;

  final List<Subject> _webPreviewSubjects = [
    const Subject(
      id: 1,
      name: 'Operating Systems',
      colorHex: '#6366F1',
      iconKey: 'code',
      createdAt: 1,
      slideCount: 24,
      masteredCount: 17,
    ),
    const Subject(
      id: 2,
      name: 'DBMS',
      colorHex: '#10B981',
      iconKey: 'db',
      createdAt: 2,
      slideCount: 18,
      masteredCount: 12,
    ),
    const Subject(
      id: 3,
      name: 'Computer Networks',
      colorHex: '#06B6D4',
      iconKey: 'network',
      createdAt: 3,
      slideCount: 15,
      masteredCount: 6,
    ),
    const Subject(
      id: 4,
      name: 'Discrete Math',
      colorHex: '#F59E0B',
      iconKey: 'math',
      createdAt: 4,
      slideCount: 11,
      masteredCount: 9,
    ),
  ];

  @override
  Future<List<Subject>> build() async {
    final subjects = kIsWeb
        ? List<Subject>.from(_webPreviewSubjects)
        : await _db.getSubjectsWithStats();
    // Auto-select Timetable matched subject if active, else first subject
    if (subjects.isNotEmpty && ref.read(selectedSubjectIdProvider) == null) {
      final matchedSlot = ref.read(activeTimetableMatchProvider);
      final matchedValid = matchedSlot != null &&
          subjects.any((s) => s.id == matchedSlot.subjectId);
      final targetId =
          matchedValid ? matchedSlot.subjectId : subjects.first.id;
      Future.microtask(() {
        ref.read(selectedSubjectIdProvider.notifier).state = targetId;
      });
    }
    if (!kIsWeb) {
      unawaited(OcrQueueService.instance.resumePending());
    }
    return subjects;
  }

  Future<void> refresh() async {
    if (kIsWeb) {
      state = AsyncData(List<Subject>.from(_webPreviewSubjects));
      return;
    }
    state = const AsyncLoading();
    state = AsyncData(await _db.getSubjectsWithStats());
  }

  Future<Subject> createSubject({
    required String name,
    required String colorHex,
    String iconKey = 'book',
  }) async {
    if (kIsWeb) {
      final created = Subject(
        id: _webPreviewSubjects.length + 1,
        name: name.trim(),
        colorHex: colorHex,
        iconKey: iconKey,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      );
      _webPreviewSubjects.add(created);
      ref.read(selectedSubjectIdProvider.notifier).state = created.id;
      await refresh();
      return created;
    }

    final subject = Subject(
      name: name.trim(),
      colorHex: colorHex,
      iconKey: iconKey,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    final inserted = await _db.insertSubject(subject);
    ref.read(selectedSubjectIdProvider.notifier).state = inserted.id;
    await refresh();
    return inserted;
  }

  Future<void> renameSubject(Subject subject, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    if (kIsWeb) {
      final idx = _webPreviewSubjects.indexWhere((s) => s.id == subject.id);
      if (idx != -1) {
        _webPreviewSubjects[idx] =
            _webPreviewSubjects[idx].copyWith(name: trimmed);
      }
      await refresh();
      return;
    }
    await _db.updateSubject(subject.copyWith(name: trimmed));
    await refresh();
  }

  Future<void> deleteSubject(int subjectId) async {
    if (kIsWeb) {
      _webPreviewSubjects.removeWhere((s) => s.id == subjectId);
      if (ref.read(selectedSubjectIdProvider) == subjectId) {
        ref.read(selectedSubjectIdProvider.notifier).state =
            _webPreviewSubjects.isNotEmpty
                ? _webPreviewSubjects.first.id
                : null;
      }
      await refresh();
      return;
    }

    await _db.deleteSubject(subjectId);
    await _files.deleteSubjectFolder(subjectId);
    final remaining = await _db.getSubjectsWithStats();
    if (ref.read(selectedSubjectIdProvider) == subjectId) {
      ref.read(selectedSubjectIdProvider.notifier).state =
          remaining.isNotEmpty ? remaining.first.id : null;
    }
    state = AsyncData(remaining);
  }
}
