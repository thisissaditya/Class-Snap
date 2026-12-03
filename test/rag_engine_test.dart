import 'dart:typed_data';
import 'package:class_snap/core/database/models/note_item.dart';
import 'package:class_snap/features/assistant/services/pdf_parser_service.dart';
import 'package:class_snap/features/assistant/services/rag_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RagEngine', () {
    test('chunkText splits long notes with overlap', () {
      final longText = List.generate(
        20,
        (i) => 'Sentence $i explains Banker algorithm safe state calculation.',
      ).join(' ');

      final chunks = RagEngine.chunkText(longText, chunkSize: 180, overlap: 40);
      expect(chunks.length, greaterThan(2));
      expect(chunks.every((c) => c.length <= 185), isTrue);
    });

    test('enforces subject-scoped retrieval and returns source references', () {
      const chunks = [
        NoteChunk(
          id: 1,
          noteId: 10,
          subjectId: 1,
          noteTitle: 'OS Deadlocks',
          chunkIndex: 0,
          content:
              'Banker algorithm prevents deadlocks by checking safe sequence using Need = Max - Allocation.',
        ),
        NoteChunk(
          id: 2,
          noteId: 20,
          subjectId: 2,
          noteTitle: 'DBMS Normalization',
          chunkIndex: 0,
          content:
              'BCNF removes transitive and partial dependencies in relational schemas.',
        ),
      ];

      // Query for DBMS topic while scoped to Subject 1 (OS) -> must NOT leak Subject 2!
      final leakedCheck = RagEngine.retrieve(
        query: 'What is BCNF normalization?',
        subjectId: 1,
        subjectChunks: chunks,
      );
      expect(leakedCheck.isNoAnswer, isTrue);
      expect(leakedCheck.sources, isEmpty);

      // Query for OS topic while scoped to Subject 1 -> returns exact source reference
      final validCheck = RagEngine.retrieve(
        query: 'How does Banker algorithm prevent deadlocks?',
        subjectId: 1,
        subjectChunks: chunks,
      );
      expect(validCheck.isNoAnswer, isFalse);
      expect(validCheck.sources.length, 1);
      expect(validCheck.sources.first.noteTitle, 'OS Deadlocks');
      expect(validCheck.sources.first.excerpt, contains('Banker algorithm'));
    });

    test('triggers deterministic no-answer behavior for out-of-scope queries', () {
      const chunks = [
        NoteChunk(
          id: 1,
          noteId: 10,
          subjectId: 1,
          noteTitle: 'OS Scheduling',
          chunkIndex: 0,
          content: 'Round Robin uses a fixed time quantum for CPU scheduling.',
        ),
      ];

      final result = RagEngine.retrieve(
        query: 'Who won the 2026 FIFA World Cup?',
        subjectId: 1,
        subjectChunks: chunks,
      );

      expect(result.isNoAnswer, isTrue);
      expect(result.sources, isEmpty);
      expect(result.extractiveSummary, contains('Not found in your notes'));
    });

    test('PdfParserService rejects non-PDF files via magic-byte check', () {
      final fakeBytes = Uint8List.fromList('NOT_A_PDF_FILE'.codeUnits);
      expect(PdfParserService.hasPdfMagicBytes(fakeBytes), isFalse);

      final validHeader = Uint8List.fromList('%PDF-1.7\n'.codeUnits);
      expect(PdfParserService.hasPdfMagicBytes(validHeader), isTrue);
    });
  });
}
