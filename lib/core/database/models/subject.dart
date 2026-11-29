import 'package:flutter/foundation.dart';

@immutable
class Subject {
  const Subject({
    this.id,
    required this.name,
    required this.colorHex,
    this.iconKey = 'book',
    required this.createdAt,
    this.slideCount = 0,
    this.masteredCount = 0,
  });

  final int? id;
  final String name;
  final String colorHex;
  final String iconKey;
  final int createdAt;
  final int slideCount;
  final int masteredCount;

  double get masteryProgress =>
      slideCount == 0 ? 0.0 : (masteredCount / slideCount).clamp(0.0, 1.0);

  int get masteryPercent => (masteryProgress * 100).round();

  double get revisionProgress => masteryProgress;
  int get revisionPercent => masteryPercent;

  Subject copyWith({
    int? id,
    String? name,
    String? colorHex,
    String? iconKey,
    int? createdAt,
    int? slideCount,
    int? masteredCount,
  }) {
    return Subject(
      id: id ?? this.id,
      name: name ?? this.name,
      colorHex: colorHex ?? this.colorHex,
      iconKey: iconKey ?? this.iconKey,
      createdAt: createdAt ?? this.createdAt,
      slideCount: slideCount ?? this.slideCount,
      masteredCount: masteredCount ?? this.masteredCount,
    );
  }

  factory Subject.fromMap(Map<String, Object?> map) {
    return Subject(
      id: map['id'] as int,
      name: map['name'] as String,
      colorHex: map['color_hex'] as String,
      iconKey: (map['icon_key'] as String?) ?? 'book',
      createdAt: map['created_at'] as int,
      slideCount: (map['slide_count'] as int?) ?? 0,
      masteredCount: (map['mastered_count'] as int?) ?? 0,
    );
  }

  Map<String, Object?> toInsertMap() {
    return {
      'name': name,
      'color_hex': colorHex,
      'icon_key': iconKey,
      'created_at': createdAt,
    };
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'color_hex': colorHex,
      'icon_key': iconKey,
      'created_at': createdAt,
    };
  }
}
