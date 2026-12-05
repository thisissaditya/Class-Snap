import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/db_helper.dart';
import '../../../core/database/models/timetable_slot.dart';
import '../../../core/notifications/notification_service.dart';
import '../../dashboard/providers/subjects_provider.dart';

/// Reactive weekly timetable slots (SQLite on mobile, session memory on Web).
final timetableProvider =
    AsyncNotifierProvider<TimetableNotifier, List<TimetableSlot>>(
  TimetableNotifier.new,
);

/// Currently active auto-matched timetable slot for [DateTime.now()], if any.
final activeTimetableMatchProvider = Provider<TimetableSlot?>((ref) {
  final slots = ref.watch(timetableProvider).valueOrNull ?? const [];
  final now = DateTime.now();
  for (final slot in slots) {
    if (slot.matchesDateTime(now)) return slot;
  }
  return null;
});

class TimetableNotifier extends AsyncNotifier<List<TimetableSlot>> {
  final List<TimetableSlot> _webSlots = [];
  int _nextWebId = 1;

  @override
  Future<List<TimetableSlot>> build() async {
    if (kIsWeb) {
      return List<TimetableSlot>.from(_webSlots);
    }
    return DbHelper.instance.getTimetableSlots();
  }

  void _syncNotifications(List<TimetableSlot> slots) {
    if (kIsWeb) return;
    final subjects = ref.read(subjectsProvider).valueOrNull ?? const [];
    unawaited(
      NotificationService.instance.syncTimetableReminders(
        slots: slots,
        subjects: subjects,
      ),
    );
  }

  void replaceWebSlots(List<TimetableSlot> next) {
    _webSlots
      ..clear()
      ..addAll(next);
    var maxId = 0;
    for (final slot in _webSlots) {
      if ((slot.id ?? 0) > maxId) maxId = slot.id!;
    }
    _nextWebId = maxId + 1;
    state = AsyncData(List<TimetableSlot>.from(_webSlots));
  }

  Future<void> addSlot({
    required int subjectId,
    required int dayOfWeek,
    required int startMinutes,
    required int endMinutes,
  }) async {
    if (endMinutes <= startMinutes) {
      throw const FormatException('End time must be after start time.');
    }

    if (kIsWeb) {
      _webSlots.add(
        TimetableSlot(
          id: _nextWebId++,
          subjectId: subjectId,
          dayOfWeek: dayOfWeek,
          startMinutes: startMinutes,
          endMinutes: endMinutes,
        ),
      );
      _webSlots.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
      state = AsyncData(List<TimetableSlot>.from(_webSlots));
      return;
    }

    await DbHelper.instance.insertTimetableSlot(
      TimetableSlot(
        subjectId: subjectId,
        dayOfWeek: dayOfWeek,
        startMinutes: startMinutes,
        endMinutes: endMinutes,
      ),
    );
    final next = await DbHelper.instance.getTimetableSlots();
    state = AsyncData(next);
    _syncNotifications(next);
  }

  Future<void> deleteSlot(int id) async {
    if (kIsWeb) {
      _webSlots.removeWhere((s) => s.id == id);
      state = AsyncData(List<TimetableSlot>.from(_webSlots));
      return;
    }
    await DbHelper.instance.deleteTimetableSlot(id);
    final next = await DbHelper.instance.getTimetableSlots();
    state = AsyncData(next);
    _syncNotifications(next);
  }

  Future<void> refreshReminders() async {
    final slots = state.valueOrNull ?? await future;
    _syncNotifications(slots);
  }
}
