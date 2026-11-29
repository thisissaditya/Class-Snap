import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/db_helper.dart';
import '../../../core/database/models/subject.dart';
import '../../../core/storage/local_file_service.dart';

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

  @override
  Future<List<Subject>> build() async {
    final subjects = await _db.getSubjectsWithStats();
    // Auto-select first subject if none is selected yet
    if (subjects.isNotEmpty && ref.read(selectedSubjectIdProvider) == null) {
      Future.microtask(() {
        ref.read(selectedSubjectIdProvider.notifier).state = subjects.first.id;
      });
    }
    return subjects;
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = AsyncData(await _db.getSubjectsWithStats());
  }

  Future<Subject> createSubject({
    required String name,
    required String colorHex,
    String iconKey = 'book',
  }) async {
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
    await _db.updateSubject(subject.copyWith(name: trimmed));
    await refresh();
  }

  Future<void> deleteSubject(int subjectId) async {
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
