import 'package:flutter/foundation.dart';

@immutable
class TimetableSlot {
  const TimetableSlot({
    required this.id,
    required this.subjectId,
    required this.dayOfWeek,
    required this.startMinutes,
    required this.endMinutes,
  });

  final int id;
  final int subjectId;

  /// 1 (Monday) through 7 (Sunday)
  final int dayOfWeek;

  /// Minutes since midnight (e.g., 10:15 AM = 615)
  final int startMinutes;
  final int endMinutes;

  factory TimetableSlot.fromMap(Map<String, Object?> map) {
    return TimetableSlot(
      id: map['id'] as int,
      subjectId: map['subject_id'] as int,
      dayOfWeek: map['day_of_week'] as int,
      startMinutes: map['start_minutes'] as int,
      endMinutes: map['end_minutes'] as int,
    );
  }

  Map<String, Object?> toInsertMap() {
    return {
      'subject_id': subjectId,
      'day_of_week': dayOfWeek,
      'start_minutes': startMinutes,
      'end_minutes': endMinutes,
    };
  }
}
