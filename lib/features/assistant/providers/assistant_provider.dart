import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/db_helper.dart';
import '../../../core/database/models/note_item.dart';
import '../../folder_detail/providers/slides_provider.dart';
import '../services/byok_ai_service.dart';
import '../services/pdf_parser_service.dart';
import '../services/rag_engine.dart';

final byokSettingsProvider =
    AsyncNotifierProvider<ByokSettingsNotifier, ByokSettings>(
  ByokSettingsNotifier.new,
);

class ByokSettingsNotifier extends AsyncNotifier<ByokSettings> {
  @override
  Future<ByokSettings> build() => ByokAiService.instance.loadSettings();

  Future<void> updateSettings(ByokSettings next) async {
    await ByokAiService.instance.saveSettings(next);
    state = AsyncData(next);
  }

  Future<void> clearKey() async {
    await ByokAiService.instance.clearKey();
    state = AsyncData(await ByokAiService.instance.loadSettings());
  }
}

final notesBySubjectProvider =
    AsyncNotifierProvider.family<NotesBySubjectNotifier, List<NoteItem>, int>(
  NotesBySubjectNotifier.new,
);

class NotesBySubjectNotifier extends FamilyAsyncNotifier<List<NoteItem>, int> {
  final List<NoteItem> _webNotes = [];
  final List<NoteChunk> _webChunks = [];
  int _nextWebId = 100;

  @override
  Future<List<NoteItem>> build(int arg) async {
    if (kIsWeb) {
      return List<NoteItem>.from(_webNotes);
    }
    return DbHelper.instance.getNotesForSubject(arg);
  }

  void replaceWebNotesAndChunks(
    List<NoteItem> notes,
    List<NoteChunk> chunks,
  ) {
    _webNotes
      ..clear()
      ..addAll(notes);
    _webChunks
      ..clear()
      ..addAll(chunks);
    var maxId = 100;
    for (final n in _webNotes) {
      if ((n.id ?? 0) > maxId) maxId = n.id!;
    }
    for (final c in _webChunks) {
      if ((c.id ?? 0) > maxId) maxId = c.id!;
    }
    _nextWebId = maxId + 1;
    state = AsyncData(List<NoteItem>.from(_webNotes));
  }

  Future<void> addTextNote({
    required String title,
    required String content,
  }) async {
    final cleanTitle = PdfParserService.sanitizeExtractedText(title);
    final resolvedTitle = cleanTitle.isEmpty ? 'Untitled Note' : cleanTitle;
    final cleanContent = PdfParserService.sanitizeExtractedText(content);
    if (cleanContent.isEmpty) return;
    if (cleanContent.length > PdfParserService.maxTextNoteChars) {
      throw const FormatException('Note exceeds 200,000 character limit.');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final rawChunks = RagEngine.chunkText(cleanContent);

    if (kIsWeb) {
      final noteId = _nextWebId++;
      final note = NoteItem(
        id: noteId,
        subjectId: arg,
        title: resolvedTitle,
        content: cleanContent,
        createdAt: now,
        updatedAt: now,
      );
      _webNotes.insert(0, note);
      for (var i = 0; i < rawChunks.length; i++) {
        _webChunks.add(
          NoteChunk(
            id: _nextWebId++,
            noteId: noteId,
            subjectId: arg,
            noteTitle: resolvedTitle,
            chunkIndex: i,
            content: rawChunks[i],
          ),
        );
      }
      state = AsyncData(List<NoteItem>.from(_webNotes));
      return;
    }

    await DbHelper.instance.insertNoteWithChunks(
      note: NoteItem(
        subjectId: arg,
        title: resolvedTitle,
        content: cleanContent,
        createdAt: now,
        updatedAt: now,
      ),
      chunks: [
        for (var i = 0; i < rawChunks.length; i++)
          (chunkIndex: i, pageNumber: null, content: rawChunks[i]),
      ],
    );
    state = AsyncData(await DbHelper.instance.getNotesForSubject(arg));
  }

  Future<void> updateTextNote(
    NoteItem existing, {
    required String title,
    required String content,
  }) async {
    if (existing.id == null || existing.sourceType != NoteSourceType.text) return;
    final cleanTitle = PdfParserService.sanitizeExtractedText(title);
    final resolvedTitle = cleanTitle.isEmpty ? 'Untitled Note' : cleanTitle;
    final cleanContent = PdfParserService.sanitizeExtractedText(content);
    if (cleanContent.isEmpty) return;
    if (cleanContent.length > PdfParserService.maxTextNoteChars) {
      throw const FormatException('Note exceeds 200,000 character limit.');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final rawChunks = RagEngine.chunkText(cleanContent);

    if (kIsWeb) {
      final idx = _webNotes.indexWhere((n) => n.id == existing.id);
      if (idx != -1) {
        _webNotes[idx] = existing.copyWith(
          title: resolvedTitle,
          content: cleanContent,
          updatedAt: now,
        );
      }
      _webChunks.removeWhere((c) => c.noteId == existing.id);
      for (var i = 0; i < rawChunks.length; i++) {
        _webChunks.add(
          NoteChunk(
            id: _nextWebId++,
            noteId: existing.id!,
            subjectId: arg,
            noteTitle: resolvedTitle,
            chunkIndex: i,
            content: rawChunks[i],
          ),
        );
      }
      state = AsyncData(List<NoteItem>.from(_webNotes));
      return;
    }

    await DbHelper.instance.updateNoteWithChunks(
      note: existing.copyWith(
        title: resolvedTitle,
        content: cleanContent,
        updatedAt: now,
      ),
      chunks: [
        for (var i = 0; i < rawChunks.length; i++)
          (chunkIndex: i, pageNumber: null, content: rawChunks[i]),
      ],
    );
    state = AsyncData(await DbHelper.instance.getNotesForSubject(arg));
  }

  Future<void> importPdf({
    required String fileName,
    required Uint8List bytes,
  }) async {
    // Run PDF text extraction off the UI isolate on native platforms.
    final parsed = await compute(PdfParserService.extractPageChunks, bytes);
    final now = DateTime.now().millisecondsSinceEpoch;
    final cleanTitle = fileName
        .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')
        .trim();
    final safeTitle = cleanTitle.isEmpty ? 'Imported PDF' : cleanTitle;

    if (kIsWeb) {
      final noteId = _nextWebId++;
      _webNotes.insert(
        0,
        NoteItem(
          id: noteId,
          subjectId: arg,
          title: safeTitle,
          content: parsed.fullText,
          sourceType: NoteSourceType.pdf,
          pageCount: parsed.pageCount,
          createdAt: now,
          updatedAt: now,
        ),
      );
      for (final c in parsed.chunks) {
        _webChunks.add(
          NoteChunk(
            id: _nextWebId++,
            noteId: noteId,
            subjectId: arg,
            noteTitle: safeTitle,
            sourceType: NoteSourceType.pdf,
            chunkIndex: c.chunkIndex,
            pageNumber: c.pageNumber,
            content: c.content,
          ),
        );
      }
      state = AsyncData(List<NoteItem>.from(_webNotes));
      return;
    }

    await DbHelper.instance.insertNoteWithChunks(
      note: NoteItem(
        subjectId: arg,
        title: safeTitle,
        content: parsed.fullText,
        sourceType: NoteSourceType.pdf,
        pageCount: parsed.pageCount,
        createdAt: now,
        updatedAt: now,
      ),
      chunks: parsed.chunks,
    );
    state = AsyncData(await DbHelper.instance.getNotesForSubject(arg));
  }

  Future<void> deleteNote(NoteItem note) async {
    if (note.id == null) return;
    if (kIsWeb) {
      _webNotes.removeWhere((n) => n.id == note.id);
      _webChunks.removeWhere((c) => c.noteId == note.id);
      state = AsyncData(List<NoteItem>.from(_webNotes));
      return;
    }
    await DbHelper.instance.deleteNote(note.id!, arg);
    state = AsyncData(await DbHelper.instance.getNotesForSubject(arg));
  }

  Future<List<NoteChunk>> getSubjectChunks() async {
    if (kIsWeb) {
      final combined =
          _webChunks.where((c) => c.subjectId == arg).toList();

      // Include Phase 1 slide annotations/topics scoped to this subject.
      final slides = await ref.read(slidesBySubjectProvider(arg).future);
      for (var i = 0; i < slides.length; i++) {
        final s = slides[i];
        final text = [s.topicLabel, s.noteText, s.ocrText]
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty)
            .join('. ');
        if (text.isEmpty) continue;
        final parts = RagEngine.chunkText(text);
        final title = s.topicLabel.trim().isNotEmpty
            ? 'Slide ${i + 1}: ${s.topicLabel.trim()}'
            : 'Slide ${i + 1}';
        for (var j = 0; j < parts.length; j++) {
          combined.add(
            NoteChunk(
              id: -(s.id ?? (i + 1)) * 100 - j,
              noteId: -(s.id ?? (i + 1)),
              subjectId: arg,
              noteTitle: title,
              sourceType: NoteSourceType.slide,
              chunkIndex: j,
              pageNumber: i + 1,
              content: parts[j],
            ),
          );
        }
      }
      return combined;
    }
    return DbHelper.instance.getChunksForSubject(arg);
  }
}

final chatHistoryProvider =
    AsyncNotifierProvider.family<ChatHistoryNotifier, List<ChatMessage>, int>(
  ChatHistoryNotifier.new,
);

class ChatHistoryNotifier extends FamilyAsyncNotifier<List<ChatMessage>, int> {
  final List<ChatMessage> _webMessages = [];

  @override
  Future<List<ChatMessage>> build(int arg) async {
    if (kIsWeb) return List<ChatMessage>.from(_webMessages);
    return DbHelper.instance.getChatHistory(arg);
  }

  Future<void> askQuestion(String question) async {
    final trimmed = question.trim();
    if (trimmed.isEmpty) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final userMsg = ChatMessage(
      subjectId: arg,
      role: ChatRole.user,
      content: trimmed,
      createdAt: now,
    );

    if (kIsWeb) {
      _webMessages.add(userMsg);
      state = AsyncData(List<ChatMessage>.from(_webMessages));
    } else {
      await DbHelper.instance.insertChatMessage(userMsg);
      state = AsyncData(await DbHelper.instance.getChatHistory(arg));
    }

    // 1. Subject-scoped on-device retrieval (notes + PDFs + slide notes)
    final chunks =
        await ref.read(notesBySubjectProvider(arg).notifier).getSubjectChunks();
    final retrieval = RagEngine.retrieve(
      query: trimmed,
      subjectId: arg,
      subjectChunks: chunks,
    );

    // 2. Deterministic No-Answer Gate vs Optional BYOK AI Synthesis
    final String answerText;
    var finalIsNoAnswer = retrieval.isNoAnswer;
    var finalCitations = retrieval.sources;

    if (retrieval.isNoAnswer) {
      answerText = retrieval.extractiveSummary;
    } else {
      final settings = await ref.read(byokSettingsProvider.future);
      final synthesized = await ByokAiService.instance.synthesizeAnswer(
        question: trimmed,
        sources: retrieval.sources,
        extractiveFallback: retrieval.extractiveSummary,
        settings: settings,
      );
      answerText = synthesized.text;
      if (synthesized.modelRefused) {
        finalIsNoAnswer = true;
        finalCitations = const [];
      }
    }

    final assistantMsg = ChatMessage(
      subjectId: arg,
      role: ChatRole.assistant,
      content: answerText,
      citations: finalCitations,
      isNoAnswer: finalIsNoAnswer,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    if (kIsWeb) {
      _webMessages.add(assistantMsg);
      state = AsyncData(List<ChatMessage>.from(_webMessages));
    } else {
      await DbHelper.instance.insertChatMessage(assistantMsg);
      state = AsyncData(await DbHelper.instance.getChatHistory(arg));
    }
  }

  Future<void> clearHistory() async {
    if (kIsWeb) {
      _webMessages.clear();
      state = const AsyncData([]);
      return;
    }
    await DbHelper.instance.clearChatHistory(arg);
    state = const AsyncData([]);
  }

  void replaceWebMessages(List<ChatMessage> next) {
    _webMessages
      ..clear()
      ..addAll(next);
    state = AsyncData(List<ChatMessage>.from(_webMessages));
  }
}
