import 'package:class_snap/app.dart';
import 'package:class_snap/core/database/models/note_item.dart';
import 'package:class_snap/core/database/models/slide_item.dart';
import 'package:class_snap/core/database/models/subject.dart';
import 'package:class_snap/features/assistant/notes_assistant_screen.dart';
import 'package:class_snap/features/assistant/providers/assistant_provider.dart';
import 'package:class_snap/features/assistant/services/byok_ai_service.dart';
import 'package:class_snap/features/dashboard/providers/subjects_provider.dart';
import 'package:class_snap/features/folder_detail/folder_detail_screen.dart';
import 'package:class_snap/features/folder_detail/providers/slides_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSubjectsNotifier extends SubjectsNotifier {
  @override
  Future<List<Subject>> build() async => const [
        Subject(
          id: 1,
          name: 'Operating Systems',
          colorHex: '#6366F1',
          createdAt: 1,
        ),
      ];
}

class _FakeByokNotifier extends ByokSettingsNotifier {
  @override
  Future<ByokSettings> build() async => const ByokSettings();
}

class _FakeNotesNotifier extends NotesBySubjectNotifier {
  @override
  Future<List<NoteItem>> build(int arg) async => const [
        NoteItem(
          id: 1,
          subjectId: 1,
          title: 'Deadlocks Note',
          content: 'Banker algorithm checks safe sequence.',
          createdAt: 1,
          updatedAt: 1,
        ),
      ];
}

class _FakeChatNotifier extends ChatHistoryNotifier {
  @override
  Future<List<ChatMessage>> build(int arg) async => const [
        ChatMessage(
          id: 1,
          subjectId: 1,
          role: ChatRole.user,
          content: 'What is Banker algorithm?',
          createdAt: 1,
        ),
        ChatMessage(
          id: 2,
          subjectId: 1,
          role: ChatRole.assistant,
          content: 'Found supporting passage checking safe sequence [1].',
          citations: [
            SourceReference(
              noteId: 1,
              noteTitle: 'Deadlocks Note',
              chunkIndex: 0,
              excerpt: 'Banker algorithm checks safe sequence.',
              score: 0.91,
            ),
          ],
          createdAt: 2,
        ),
        ChatMessage(
          id: 3,
          subjectId: 1,
          role: ChatRole.assistant,
          content: 'Not found in your notes.',
          isNoAnswer: true,
          createdAt: 3,
        ),
      ];
}

class _FakeSlidesNotifier extends SlidesBySubjectNotifier {
  @override
  Future<List<SlideItem>> build(int arg) async => const [
        SlideItem(
          id: 1,
          subjectId: 1,
          topicLabel: 'Deadlock Prevention',
          imageRelPath: 'demo://slide_1',
          sortOrder: 0,
          revisionStatus: RevisionStatus.mastered,
          capturedAt: 1,
        ),
      ];
}

void main() {
  testWidgets('ClassSnapApp renders mobile dashboard & active spotlight',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subjectsProvider.overrideWith(_FakeSubjectsNotifier.new),
        ],
        child: const ClassSnapApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Class Snap'), findsOneWidget);
    expect(find.text('Operating Systems'), findsWidgets);
    expect(find.text('ACTIVE STUDY FOCUS'), findsOneWidget);
  });

  testWidgets('ClassSnapApp renders desktop navigation rail on wide screens',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subjectsProvider.overrideWith(_FakeSubjectsNotifier.new),
        ],
        child: const ClassSnapApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Study Vault'), findsOneWidget);
    expect(find.text('SUBJECT FOLDERS'), findsOneWidget);
    expect(find.text('Vault Mastery'), findsOneWidget);
  });

  testWidgets('FolderDetailScreen renders slides & toggles grid view',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subjectsProvider.overrideWith(_FakeSubjectsNotifier.new),
          slidesBySubjectProvider.overrideWith(_FakeSlidesNotifier.new),
        ],
        child: const MaterialApp(
          home: FolderDetailScreen(subjectId: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Operating Systems'), findsOneWidget);
    expect(find.text('Deadlock Prevention'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    expect(find.text('01'), findsOneWidget);
  });

  testWidgets('NotesAssistantScreen displays citations, inspector & no-answer badge',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subjectsProvider.overrideWith(_FakeSubjectsNotifier.new),
          byokSettingsProvider.overrideWith(_FakeByokNotifier.new),
          notesBySubjectProvider.overrideWith(_FakeNotesNotifier.new),
          chatHistoryProvider.overrideWith(_FakeChatNotifier.new),
        ],
        child: const MaterialApp(
          home: NotesAssistantScreen(subjectId: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Operating Systems Assistant'), findsOneWidget);
    expect(find.text('No-Answer Gate · Not in your notes'), findsOneWidget);
    expect(find.textContaining('Deadlocks Note'), findsOneWidget);

    // Tap Source Reference chip -> Passage Inspector opens
    await tester.tap(find.byType(ActionChip).first);
    await tester.pumpAndSettle();

    expect(find.text('91% match'), findsOneWidget);
    expect(find.text('Banker algorithm checks safe sequence.'), findsOneWidget);
  });
}
