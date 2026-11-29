import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/db_helper.dart';
import '../../../core/database/models/slide_item.dart';
import '../../../core/storage/local_file_service.dart';
import '../../dashboard/providers/subjects_provider.dart';

/// Family provider loading ordered lecture slides for a given [subjectId].
final slidesBySubjectProvider = AsyncNotifierProvider.family<
    SlidesBySubjectNotifier, List<SlideItem>, int>(
  SlidesBySubjectNotifier.new,
);

class SlidesBySubjectNotifier extends FamilyAsyncNotifier<List<SlideItem>, int> {
  @override
  Future<List<SlideItem>> build(int arg) async {
    return DbHelper.instance.getSlidesForSubject(arg);
  }

  Future<void> refresh() async {
    state = AsyncData(await DbHelper.instance.getSlidesForSubject(arg));
  }

  /// Saves a captured JPEG to `app_vault/subjects/sub_{id}/slides/` and appends
  /// it to SQLite with `sort_order = MAX + 1`.
  Future<SlideItem> addCapturedSlide(File rawPhoto, {String topicLabel = ''}) async {
    final relPath = await LocalFileService.instance.saveSlideImage(
      subjectId: arg,
      sourceFile: rawPhoto,
    );
    final nextOrder = await DbHelper.instance.getNextSortOrder(arg);
    final inserted = await DbHelper.instance.insertSlide(
      SlideItem(
        subjectId: arg,
        topicLabel: topicLabel,
        imageRelPath: relPath,
        sortOrder: nextOrder,
        capturedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await refresh();
    ref.invalidate(subjectsProvider);
    return inserted;
  }

  /// Optimistically reorders slides in memory and persists via atomic SQLite batch.
  Future<void> reorder(int oldIndex, int newIndex) async {
    final current = List<SlideItem>.from(state.valueOrNull ?? []);
    if (oldIndex < 0 || oldIndex >= current.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= current.length) return;

    final moved = current.removeAt(oldIndex);
    current.insert(newIndex, moved);

    final reindexed = [
      for (var i = 0; i < current.length; i++) current[i].copyWith(sortOrder: i),
    ];

    state = AsyncData(reindexed);
    await DbHelper.instance.batchUpdateSortOrder(reindexed);
  }

  Future<void> updateTopicLabel(SlideItem slide, String topicLabel) async {
    await DbHelper.instance.updateSlide(slide.copyWith(topicLabel: topicLabel.trim()));
    await refresh();
  }

  Future<void> updateNoteText(SlideItem slide, String noteText) async {
    await DbHelper.instance.updateSlide(slide.copyWith(noteText: noteText.trim()));
    await refresh();
  }

  Future<void> setRevisionStatus(SlideItem slide, RevisionStatus status) async {
    await DbHelper.instance.updateSlide(slide.copyWith(revisionStatus: status));
    await refresh();
    ref.invalidate(subjectsProvider);
  }

  Future<void> deleteSlide(SlideItem slide) async {
    if (slide.id == null) return;
    await DbHelper.instance.deleteSlide(slide.id!);
    await LocalFileService.instance.deleteRelativeFile(slide.imageRelPath);
    await refresh();
    ref.invalidate(subjectsProvider);
  }
}
