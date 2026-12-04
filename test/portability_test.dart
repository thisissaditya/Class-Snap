import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:class_snap/core/database/models/note_item.dart';
import 'package:class_snap/core/database/models/slide_item.dart';
import 'package:class_snap/core/database/models/subject.dart';
import 'package:class_snap/core/database/models/timetable_slot.dart';
import 'package:class_snap/features/assistant/providers/assistant_provider.dart';
import 'package:class_snap/features/assistant/services/pdf_parser_service.dart';
import 'package:class_snap/features/camera/camera_screen.dart';
import 'package:class_snap/features/dashboard/dashboard_screen.dart';
import 'package:class_snap/features/dashboard/providers/subjects_provider.dart';
import 'package:class_snap/features/folder_detail/folder_detail_screen.dart';
import 'package:class_snap/features/folder_detail/providers/slides_provider.dart';
import 'package:class_snap/features/portability/services/pdf_export_service.dart';
import 'package:class_snap/features/portability/services/zip_backup_service.dart';
import 'package:class_snap/features/portability/widgets/portability_sheet.dart';
import 'package:class_snap/features/timetable/providers/timetable_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestSubjectsNotifier extends SubjectsNotifier {
  @override
  Future<List<Subject>> build() async => const [
        Subject(
          id: 1,
          name: 'Operating Systems',
          colorHex: '#6366F1',
          slideCount: 1,
          createdAt: 1,
        ),
      ];
}

class _TestSlidesNotifier extends SlidesBySubjectNotifier {
  @override
  Future<List<SlideItem>> build(int arg) async => const [
        SlideItem(
          id: 1,
          subjectId: 1,
          topicLabel: 'Deadlock Prevention',
          imageRelPath: 'demo://slide_1',
          sortOrder: 0,
          ocrText: 'Coffman conditions prevent circular wait.',
          noteText: 'Key exam topic • remember Banker algorithm — safe state.',
          revisionStatus: RevisionStatus.mastered,
          capturedAt: 1,
        ),
      ];
}

class _TestNotesNotifier extends NotesBySubjectNotifier {
  @override
  Future<List<NoteItem>> build(int arg) async => const [
        NoteItem(
          id: 1,
          subjectId: 1,
          title: 'Lecture 4 Summary',
          content: 'Paging avoids external fragmentation cleanly.',
          createdAt: 1,
          updatedAt: 1,
        ),
      ];
}

class _TestTimetableNotifier extends TimetableNotifier {
  @override
  Future<List<TimetableSlot>> build() async => const [];
}

Uint8List _zipFromArchive(Archive archive) =>
    Uint8List.fromList(ZipEncoder().encode(archive));

void main() {
  group('PdfExportService', () {
    test('builds valid parseable PDF with slides, notes, and sanitized text',
        () async {
      const subject = Subject(
        id: 1,
        name: 'Operating Systems — Sem 4',
        colorHex: '#6366F1',
        createdAt: 1700000000000,
      );
      const slides = [
        SlideItem(
          id: 1,
          subjectId: 1,
          topicLabel: 'Deadlock Avoidance • Banker',
          imageRelPath: 'demo://slide_1',
          sortOrder: 0,
          noteText: 'Important: Need = Max − Allocation → safe sequence.',
          ocrText: 'Four Coffman Conditions: Mutual Exclusion & Circular Wait.',
          revisionStatus: RevisionStatus.mastered,
          capturedAt: 1700000000000,
        ),
      ];
      const notes = [
        NoteItem(
          id: 10,
          subjectId: 1,
          title: 'Virtual Memory Notes',
          content: 'Belady anomaly happens in FIFO replacement.',
          createdAt: 1700000000000,
          updatedAt: 1700000000000,
        ),
      ];

      final pdfBytes = await PdfExportService.buildSubjectPdfBytes(
        subject: subject,
        slides: slides,
        notes: notes,
        imageLoader: (_) async => null,
        generatedAt: DateTime.utc(2026, 12, 4),
      );

      expect(PdfParserService.hasPdfMagicBytes(pdfBytes), isTrue);

      final parsed = PdfParserService.extractPageChunks(pdfBytes);
      expect(parsed.pageCount, greaterThanOrEqualTo(2));
      expect(parsed.fullText, contains('Operating Systems'));
      expect(parsed.fullText, contains('Deadlock Avoidance'));
      expect(parsed.fullText, contains('Belady anomaly'));
      expect(parsed.fullText, contains('Four Coffman Conditions'));
    });

    test('sanitizeFileName removes traversal and unsafe OS filename chars', () {
      expect(
        PdfExportService.sanitizeFileName(
          '../../OS: Lecture *1?\\notes',
          extension: 'pdf',
        ),
        'OS_Lecture_1_notes.pdf',
      );
      expect(
        PdfExportService.sanitizeFileName('...', extension: 'zip'),
        'class_snap_export.zip',
      );
    });
  });

  group('ZipBackupService Security & Round-Trip', () {
    Map<String, dynamic> sampleDb() => {
          'subjects': [
            {
              'id': 1,
              'name': 'Operating Systems',
              'color_hex': '#6366F1',
              'icon_key': 'terminal',
              'created_at': 1000,
              // Derived UI-only field should be stripped automatically
              'slide_count': 1,
            },
          ],
          'timetable': [
            {
              'id': 1,
              'subject_id': 1,
              'day_of_week': 2,
              'start_minutes': 540,
              'end_minutes': 600,
            },
          ],
          'slides': [
            {
              'id': 1,
              'subject_id': 1,
              'topic_label': 'Deadlocks',
              'image_rel_path': 'subjects/sub_1/slides/s1.png',
              'sort_order': 0,
              'ocr_text': 'Safe sequence check',
              'ocr_status': 2,
              'revision_status': 1,
              'note_text': 'Memorize Banker',
              'audio_rel_path': null,
              'captured_at': 1001,
            },
          ],
          'notes': [
            {
              'id': 10,
              'subject_id': 1,
              'title': 'Unit 2',
              'content': 'Deadlock detection algorithms',
              'source_type': 0,
              'page_count': 1,
              'created_at': 1002,
              'updated_at': 1002,
            },
          ],
          'note_chunks': [
            {
              'id': 100,
              'note_id': 10,
              'subject_id': 1,
              'chunk_index': 0,
              'page_number': 1,
              'content': 'Deadlock detection algorithms',
            },
          ],
          'chat_messages': [
            {
              'id': 50,
              'subject_id': 1,
              'role': 0,
              'content': 'Define deadlock',
              'citations_json': '[]',
              'is_no_answer': 0,
              'created_at': 1003,
            },
          ],
        };

    test('exports and validates clean ZIP backup without BYOK secrets', () {
      final pngStub = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4]);
      final zipBytes = ZipBackupService.buildBackupZipBytes(
        databaseMap: sampleDb(),
        vaultFiles: {'subjects/sub_1/slides/s1.png': pngStub},
        exportedAt: DateTime.utc(2026, 12, 4),
      );

      final decoded = ZipBackupService.decodeAndValidateBackupZip(zipBytes);
      expect(decoded.manifest['app'], 'Class Snap');
      expect(decoded.manifest['includesByokSecrets'], isFalse);
      expect(decoded.subjectCount, 1);
      expect(decoded.slideCount, 1);
      expect(decoded.noteCount, 1);
      expect(decoded.vaultFileCount, 1);
      expect(
        decoded.database['subjects']!.first.containsKey('slide_count'),
        isFalse,
      );
      expect(
        decoded.vaultFiles['subjects/sub_1/slides/s1.png'],
        equals(pngStub),
      );
    });

    test('blocks Zip-Slip traversal, absolute paths, backslashes & symlinks',
        () {
      // Backslash and traversal checks directly at path validator boundary
      for (final rawBad in [
        r'app_vault\subjects\evil.png',
        'app_vault/../secret.txt',
        '/etc/shadow',
        'C:/Users/victim/key.txt',
        'app_vault/\x00bad.png',
      ]) {
        expect(
          () => ZipBackupService.normalizeAndValidateEntryPath(rawBad),
          throwsFormatException,
          reason: 'Validator should reject $rawBad',
        );
      }

      // End-to-end ZipDecoder checks against crafted archive entries
      final maliciousPaths = [
        '../../etc/passwd',
        'app_vault/../../secret.txt',
        '/etc/shadow',
        'C:/Users/victim/key.txt',
      ];

      for (final badPath in maliciousPaths) {
        final archive = Archive()
          ..addFile(ArchiveFile.string('manifest.json', jsonEncode({
            'app': 'Class Snap',
            'formatVersion': 1,
            'schemaVersion': 2,
          })))
          ..addFile(ArchiveFile.string('database.json', jsonEncode(sampleDb())))
          ..addFile(ArchiveFile.string(badPath, 'pwned'));

        expect(
          () => ZipBackupService.decodeAndValidateBackupZip(
            _zipFromArchive(archive),
          ),
          throwsFormatException,
          reason: 'Should reject malicious entry $badPath',
        );
      }

      // Symlink entry must also be rejected
      final symlinkArchive = Archive()
        ..addFile(ArchiveFile.symlink('app_vault/link.txt', '../../etc/passwd'));
      expect(
        () => ZipBackupService.decodeAndValidateBackupZip(
          _zipFromArchive(symlinkArchive),
        ),
        throwsFormatException,
      );
    });

    test('blocks Zip-Bomb inflation and entry flooding before disk writes', () {
      // Highly compressible 256 KB buffer shrinks to <1 KB inside ZIP
      final repetitive = Uint8List.fromList(List.filled(256 * 1024, 0x41));
      final archive = Archive()
        ..addFile(ArchiveFile.string('manifest.json', jsonEncode({
          'app': 'Class Snap',
          'formatVersion': 1,
          'schemaVersion': 2,
        })))
        ..addFile(ArchiveFile.string('database.json', jsonEncode(sampleDb())))
        ..addFile(
          ArchiveFile.bytes('app_vault/subjects/sub_1/huge.bin', repetitive),
        );

      final zipBytes = _zipFromArchive(archive);
      expect(zipBytes.length, lessThan(8 * 1024));

      // Tight cap simulates 250 MB decompression bomb check deterministically
      expect(
        () => ZipBackupService.decodeAndValidateBackupZip(
          zipBytes,
          maxTotalUncompressedBytes: 64 * 1024,
        ),
        throwsFormatException,
      );

      // Too many entries check
      expect(
        () => ZipBackupService.decodeAndValidateBackupZip(
          zipBytes,
          maxArchiveEntries: 2,
        ),
        throwsFormatException,
      );
    });

    test('rejects tampered database JSON with broken FK or path traversal', () {
      final broken = sampleDb();
      broken['slides'][0]['image_rel_path'] = '../../outside_vault.png';
      expect(
        () => ZipBackupService.validateDatabasePayload(broken),
        throwsFormatException,
      );

      final orphanNote = sampleDb();
      orphanNote['notes'][0]['subject_id'] = 9999;
      expect(
        () => ZipBackupService.validateDatabasePayload(orphanNote),
        throwsFormatException,
      );
    });
  });

  group('Phase 3 Widget Smoke Tests', () {
    testWidgets('PortabilitySheet renders PDF export and ZIP backup controls',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            subjectsProvider.overrideWith(_TestSubjectsNotifier.new),
            slidesBySubjectProvider.overrideWith(_TestSlidesNotifier.new),
            notesBySubjectProvider.overrideWith(_TestNotesNotifier.new),
            timetableProvider.overrideWith(_TestTimetableNotifier.new),
          ],
          child: const MaterialApp(
            home: Scaffold(body: PortabilitySheet(initialSubjectId: 1)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Portability & Offline Backup'), findsOneWidget);
      expect(find.text('1-Tap Notes & Slides to PDF'), findsOneWidget);
      expect(find.text('Export PDF'), findsOneWidget);
      expect(find.text('Export Vault (.zip)'), findsOneWidget);
      expect(find.text('Restore (.zip)'), findsOneWidget);
      expect(
        find.textContaining('BYOK API keys stay in Android Keystore'),
        findsOneWidget,
      );
    });

    testWidgets(
        'FolderDetailScreen shows Export PDF button cleanly on narrow mobile',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            subjectsProvider.overrideWith(_TestSubjectsNotifier.new),
            slidesBySubjectProvider.overrideWith(_TestSlidesNotifier.new),
          ],
          child: const MaterialApp(
            home: FolderDetailScreen(subjectId: 1),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byIcon(Icons.picture_as_pdf_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('Export Subject to PDF'), findsOneWidget);
    });

    testWidgets('CameraScreen toggles between SINGLE and BURST 3x capture modes',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            subjectsProvider.overrideWith(_TestSubjectsNotifier.new),
            timetableProvider.overrideWith(_TestTimetableNotifier.new),
            selectedSubjectIdProvider.overrideWith((ref) => 1),
          ],
          child: const MaterialApp(
            home: CameraScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('SINGLE'), findsOneWidget);
      expect(find.text('BURST 3×'), findsNothing);

      await tester.tap(find.text('SINGLE'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('BURST 3×'), findsOneWidget);
      expect(find.text('3×'), findsOneWidget);

      // Advance FakeAsync past availableCameras() 12s timeout so no timer remains pending
      await tester.pump(const Duration(seconds: 13));
    });

    testWidgets('DashboardScreen mobile Backup pill opens PortabilitySheet',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            subjectsProvider.overrideWith(_TestSubjectsNotifier.new),
            slidesBySubjectProvider.overrideWith(_TestSlidesNotifier.new),
            notesBySubjectProvider.overrideWith(_TestNotesNotifier.new),
            timetableProvider.overrideWith(_TestTimetableNotifier.new),
          ],
          child: const MaterialApp(
            home: DashboardScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Backup'), findsOneWidget);
      await tester.tap(find.text('Backup'));
      await tester.pumpAndSettle();

      expect(find.text('Portability & Offline Backup'), findsOneWidget);
    });
  });
}
