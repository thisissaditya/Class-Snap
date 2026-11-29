import 'package:flutter/foundation.dart';

enum RevisionStatus {
  pending(0, 'Pending'),
  mastered(1, 'Mastered'),
  reviseAgain(2, 'Revise Again');

  const RevisionStatus(this.code, this.label);
  final int code;
  final String label;

  static RevisionStatus fromCode(int code) {
    return RevisionStatus.values.firstWhere(
      (e) => e.code == code,
      orElse: () => RevisionStatus.pending,
    );
  }
}

enum OcrStatus {
  pending(0),
  complete(1),
  failed(2);

  const OcrStatus(this.code);
  final int code;

  static OcrStatus fromCode(int code) {
    return OcrStatus.values.firstWhere(
      (e) => e.code == code,
      orElse: () => OcrStatus.pending,
    );
  }
}

@immutable
class SlideItem {
  const SlideItem({
    this.id,
    required this.subjectId,
    this.topicLabel = '',
    required this.imageRelPath,
    required this.sortOrder,
    this.ocrText = '',
    this.ocrStatus = OcrStatus.pending,
    this.revisionStatus = RevisionStatus.pending,
    this.noteText = '',
    this.audioRelPath,
    required this.capturedAt,
  });

  final int? id;
  final int subjectId;
  final String topicLabel;
  final String imageRelPath;
  final int sortOrder;
  final String ocrText;
  final OcrStatus ocrStatus;
  final RevisionStatus revisionStatus;
  final String noteText;
  final String? audioRelPath;
  final int capturedAt;

  bool get hasNote => noteText.trim().isNotEmpty;
  bool get hasAudio => audioRelPath != null && audioRelPath!.isNotEmpty;

  SlideItem copyWith({
    int? id,
    int? subjectId,
    String? topicLabel,
    String? imageRelPath,
    int? sortOrder,
    String? ocrText,
    OcrStatus? ocrStatus,
    RevisionStatus? revisionStatus,
    String? noteText,
    String? audioRelPath,
    bool clearAudio = false,
    int? capturedAt,
  }) {
    return SlideItem(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      topicLabel: topicLabel ?? this.topicLabel,
      imageRelPath: imageRelPath ?? this.imageRelPath,
      sortOrder: sortOrder ?? this.sortOrder,
      ocrText: ocrText ?? this.ocrText,
      ocrStatus: ocrStatus ?? this.ocrStatus,
      revisionStatus: revisionStatus ?? this.revisionStatus,
      noteText: noteText ?? this.noteText,
      audioRelPath: clearAudio ? null : (audioRelPath ?? this.audioRelPath),
      capturedAt: capturedAt ?? this.capturedAt,
    );
  }

  factory SlideItem.fromMap(Map<String, Object?> map) {
    return SlideItem(
      id: map['id'] as int,
      subjectId: map['subject_id'] as int,
      topicLabel: (map['topic_label'] as String?) ?? '',
      imageRelPath: map['image_rel_path'] as String,
      sortOrder: map['sort_order'] as int,
      ocrText: (map['ocr_text'] as String?) ?? '',
      ocrStatus: OcrStatus.fromCode((map['ocr_status'] as int?) ?? 0),
      revisionStatus:
          RevisionStatus.fromCode((map['revision_status'] as int?) ?? 0),
      noteText: (map['note_text'] as String?) ?? '',
      audioRelPath: map['audio_rel_path'] as String?,
      capturedAt: map['captured_at'] as int,
    );
  }

  Map<String, Object?> toInsertMap() {
    return {
      'subject_id': subjectId,
      'topic_label': topicLabel,
      'image_rel_path': imageRelPath,
      'sort_order': sortOrder,
      'ocr_text': ocrText,
      'ocr_status': ocrStatus.code,
      'revision_status': revisionStatus.code,
      'note_text': noteText,
      'audio_rel_path': audioRelPath,
      'captured_at': capturedAt,
    };
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      ...toInsertMap(),
    };
  }
}
