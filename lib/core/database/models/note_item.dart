import 'dart:convert';

enum NoteSourceType {
  text(0, 'Text Note'),
  pdf(1, 'PDF'),
  slide(2, 'Captured Slide');

  const NoteSourceType(this.code, this.label);
  final int code;
  final String label;

  static NoteSourceType fromCode(int? code) {
    return NoteSourceType.values.firstWhere(
      (e) => e.code == code,
      orElse: () => NoteSourceType.text,
    );
  }
}

/// A private course note or imported PDF stored locally per subject.
class NoteItem {
  const NoteItem({
    this.id,
    required this.subjectId,
    required this.title,
    required this.content,
    this.sourceType = NoteSourceType.text,
    this.pageCount = 1,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final int subjectId;
  final String title;
  final String content;
  final NoteSourceType sourceType;
  final int pageCount;
  final int createdAt;
  final int updatedAt;

  NoteItem copyWith({
    int? id,
    int? subjectId,
    String? title,
    String? content,
    NoteSourceType? sourceType,
    int? pageCount,
    int? createdAt,
    int? updatedAt,
  }) {
    return NoteItem(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      title: title ?? this.title,
      content: content ?? this.content,
      sourceType: sourceType ?? this.sourceType,
      pageCount: pageCount ?? this.pageCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        'subject_id': subjectId,
        'title': title,
        'content': content,
        'source_type': sourceType.code,
        'page_count': pageCount,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory NoteItem.fromMap(Map<String, Object?> map) {
    return NoteItem(
      id: map['id'] as int?,
      subjectId: map['subject_id'] as int,
      title: (map['title'] as String?) ?? 'Untitled Note',
      content: (map['content'] as String?) ?? '',
      sourceType: NoteSourceType.fromCode(map['source_type'] as int?),
      pageCount: (map['page_count'] as int?) ?? 1,
      createdAt: (map['created_at'] as int?) ?? 0,
      updatedAt: (map['updated_at'] as int?) ?? 0,
    );
  }
}

/// An indexed chunk of a [NoteItem] (or slide) used for on-device RAG retrieval.
class NoteChunk {
  const NoteChunk({
    this.id,
    required this.noteId,
    required this.subjectId,
    required this.noteTitle,
    this.sourceType = NoteSourceType.text,
    required this.chunkIndex,
    this.pageNumber,
    required this.content,
  });

  final int? id;
  final int noteId;
  final int subjectId;
  final String noteTitle;
  final NoteSourceType sourceType;
  final int chunkIndex;
  final int? pageNumber;
  final String content;

  Map<String, Object?> toMap() => {
        'note_id': noteId,
        'subject_id': subjectId,
        'chunk_index': chunkIndex,
        'page_number': pageNumber,
        'content': content,
      };

  factory NoteChunk.fromMap(Map<String, Object?> map) {
    return NoteChunk(
      id: map['id'] as int?,
      noteId: map['note_id'] as int,
      subjectId: map['subject_id'] as int,
      noteTitle: (map['note_title'] as String?) ?? 'Course Note',
      sourceType: NoteSourceType.fromCode(map['source_type'] as int?),
      chunkIndex: (map['chunk_index'] as int?) ?? 0,
      pageNumber: map['page_number'] as int?,
      content: (map['content'] as String?) ?? '',
    );
  }
}

/// Supporting passage citation returned by the retriever.
class SourceReference {
  const SourceReference({
    this.chunkId,
    required this.noteId,
    required this.noteTitle,
    this.sourceType = NoteSourceType.text,
    required this.chunkIndex,
    this.pageNumber,
    required this.excerpt,
    required this.score,
  });

  final int? chunkId;
  final int noteId;
  final String noteTitle;
  final NoteSourceType sourceType;
  final int chunkIndex;
  final int? pageNumber;
  final String excerpt;
  final double score;

  String get locationLabel => pageNumber != null
      ? 'Page $pageNumber · Chunk ${chunkIndex + 1}'
      : 'Chunk ${chunkIndex + 1}';

  Map<String, dynamic> toJson() => {
        'chunkId': chunkId,
        'noteId': noteId,
        'noteTitle': noteTitle,
        'sourceType': sourceType.code,
        'chunkIndex': chunkIndex,
        'pageNumber': pageNumber,
        'excerpt': excerpt,
        'score': score,
      };

  factory SourceReference.fromJson(Map<String, dynamic> json) {
    return SourceReference(
      chunkId: json['chunkId'] as int?,
      noteId: (json['noteId'] as int?) ?? 0,
      noteTitle: (json['noteTitle'] as String?) ?? 'Note',
      sourceType: NoteSourceType.fromCode(json['sourceType'] as int?),
      chunkIndex: (json['chunkIndex'] as int?) ?? 0,
      pageNumber: json['pageNumber'] as int?,
      excerpt: (json['excerpt'] as String?) ?? '',
      score: ((json['score'] as num?) ?? 0).toDouble(),
    );
  }
}

enum ChatRole {
  user(0),
  assistant(1);

  const ChatRole(this.code);
  final int code;

  static ChatRole fromCode(int? code) =>
      code == 1 ? ChatRole.assistant : ChatRole.user;
}

/// Persisted Q&A message in a subject's private Campus Notes Assistant history.
class ChatMessage {
  const ChatMessage({
    this.id,
    required this.subjectId,
    required this.role,
    required this.content,
    this.citations = const [],
    this.isNoAnswer = false,
    required this.createdAt,
  });

  final int? id;
  final int subjectId;
  final ChatRole role;
  final String content;
  final List<SourceReference> citations;
  final bool isNoAnswer;
  final int createdAt;

  Map<String, Object?> toMap() => {
        'subject_id': subjectId,
        'role': role.code,
        'content': content,
        'citations_json': jsonEncode(citations.map((c) => c.toJson()).toList()),
        'is_no_answer': isNoAnswer ? 1 : 0,
        'created_at': createdAt,
      };

  factory ChatMessage.fromMap(Map<String, Object?> map) {
    final rawJson = (map['citations_json'] as String?) ?? '[]';
    final decoded = (jsonDecode(rawJson) as List<dynamic>?) ?? const [];
    return ChatMessage(
      id: map['id'] as int?,
      subjectId: map['subject_id'] as int,
      role: ChatRole.fromCode(map['role'] as int?),
      content: (map['content'] as String?) ?? '',
      citations: decoded
          .map((e) => SourceReference.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      isNoAnswer: (map['is_no_answer'] as int?) == 1,
      createdAt: (map['created_at'] as int?) ?? 0,
    );
  }
}
