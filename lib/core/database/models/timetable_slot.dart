import 'package:flutter/foundation.dart';

@immutable
class TimetableSlot {
  const TimetableSlot({
    this.id,
    required this.subjectId,
    required this.dayOfWeek,
    required this.startMinutes,
    required this.endMinutes,
  });

  final int? id;
  final int subjectId;

  /// 1 (Monday) through 7 (Sunday)
  final int dayOfWeek;

  /// Minutes since midnight (e.g., 10:15 AM = 615)
  final int startMinutes;
  final int endMinutes;

  static const List<String> dayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  String get dayLabel =>
      (dayOfWeek >= 1 && dayOfWeek <= 7) ? dayNames[dayOfWeek - 1] : 'Mon';

  String get timeRangeLabel =>
      '${formatMinutes(startMinutes)} – ${formatMinutes(endMinutes)}';

  static String formatMinutes(int totalMinutes) {
    final clamped = totalMinutes.clamp(0, 24 * 60 - 1);
    final hour24 = clamped ~/ 60;
    final mins = clamped % 60;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    return '$hour12:${mins.toString().padLeft(2, '0')} $period';
  }

  /// Checks whether [now] falls inside this slot (with optional grace buffer).
  bool matchesDateTime(DateTime now, {int bufferMinutes = 5}) {
    if (dayOfWeek != now.weekday) return false;
    final nowMins = now.hour * 60 + now.minute;
    return nowMins >= (startMinutes - bufferMinutes) &&
        nowMins <= (endMinutes + bufferMinutes);
  }

  factory TimetableSlot.fromMap(Map<String, Object?> map) {
    return TimetableSlot(
      id: map['id'] as int?,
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
