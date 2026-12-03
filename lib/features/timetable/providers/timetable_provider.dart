import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/db_helper.dart';
import '../../../core/database/models/timetable_slot.dart';

/// Reactive weekly timetable slots (SQLite on mobile, realistic schedule on Web).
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
      if (_webSlots.isEmpty) {
        _seedWebTimetable();
      }
      return List<TimetableSlot>.from(_webSlots);
    }
    return DbHelper.instance.getTimetableSlots();
  }

  void _seedWebTimetable() {
    final now = DateTime.now();
    final currentMins = now.hour * 60 + now.minute;
    final start = (currentMins - 15).clamp(8 * 60, 20 * 60);
    final end = (start + 60).clamp(start + 30, 22 * 60);

    _webSlots.addAll([
      // Live class slot matching current demo preview time so Auto-Matcher works out-of-the-box
      TimetableSlot(
        id: _nextWebId++,
        subjectId: 1,
        dayOfWeek: now.weekday,
        startMinutes: start,
        endMinutes: end,
      ),
      TimetableSlot(
        id: _nextWebId++,
        subjectId: 2,
        dayOfWeek: now.weekday,
        startMinutes: 14 * 60,
        endMinutes: 15 * 60,
      ),
      TimetableSlot(
        id: _nextWebId++,
        subjectId: 3,
        dayOfWeek: ((now.weekday) % 7) + 1,
        startMinutes: 10 * 60,
        endMinutes: 11 * 60,
      ),
      TimetableSlot(
        id: _nextWebId++,
        subjectId: 4,
        dayOfWeek: ((now.weekday + 1) % 7) + 1,
        startMinutes: 11 * 60,
        endMinutes: 12 * 60,
      ),
    ]);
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
    state = AsyncData(await DbHelper.instance.getTimetableSlots());
  }

  Future<void> deleteSlot(int id) async {
    if (kIsWeb) {
      _webSlots.removeWhere((s) => s.id == id);
      state = AsyncData(List<TimetableSlot>.from(_webSlots));
      return;
    }
    await DbHelper.instance.deleteTimetableSlot(id);
    state = AsyncData(await DbHelper.instance.getTimetableSlots());
  }
}
