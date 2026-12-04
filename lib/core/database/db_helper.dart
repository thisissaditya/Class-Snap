import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../features/assistant/services/rag_engine.dart';
import 'models/note_item.dart';
import 'models/slide_item.dart';
import 'models/subject.dart';
import 'models/timetable_slot.dart';

/// Singleton SQLite + FTS5 database helper for Class Snap.
///
/// Enforces `PRAGMA foreign_keys = ON` on every open, maintains FTS5 sync
/// triggers for offline full-text search, and provides atomic batch transactions
/// for drag-and-drop slide reordering and chunked RAG retrieval.
class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();

  static const _dbName = 'class_snap.db';
  static const _dbVersion = 2;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, _dbName);

    return openDatabase(
      dbPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON;');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE subjects (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            color_hex TEXT NOT NULL,
            icon_key TEXT DEFAULT 'book',
            created_at INTEGER NOT NULL
          );
        ''');

        await db.execute('''
          CREATE TABLE timetable (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            subject_id INTEGER NOT NULL,
            day_of_week INTEGER NOT NULL,
            start_minutes INTEGER NOT NULL,
            end_minutes INTEGER NOT NULL,
            FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE
          );
        ''');

        await db.execute('''
          CREATE TABLE slides (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            subject_id INTEGER NOT NULL,
            topic_label TEXT DEFAULT '',
            image_rel_path TEXT NOT NULL,
            sort_order INTEGER NOT NULL,
            ocr_text TEXT DEFAULT '',
            ocr_status INTEGER DEFAULT 0,
            revision_status INTEGER DEFAULT 0,
            note_text TEXT DEFAULT '',
            audio_rel_path TEXT,
            captured_at INTEGER NOT NULL,
            FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE
          );
        ''');

        // Instant Offline Full-Text Search (FTS5)
        await db.execute('''
          CREATE VIRTUAL TABLE fts_slides USING fts5(
            slide_id UNINDEXED,
            topic_label,
            ocr_text,
            note_text
          );
        ''');

        // Keep fts_slides automatically synchronized with slides
        await db.execute('''
          CREATE TRIGGER trg_slides_ai AFTER INSERT ON slides BEGIN
            INSERT INTO fts_slides(slide_id, topic_label, ocr_text, note_text)
            VALUES (new.id, new.topic_label, new.ocr_text, new.note_text);
          END;
        ''');

        await db.execute('''
          CREATE TRIGGER trg_slides_au AFTER UPDATE OF topic_label, ocr_text, note_text ON slides BEGIN
            DELETE FROM fts_slides WHERE slide_id = old.id;
            INSERT INTO fts_slides(slide_id, topic_label, ocr_text, note_text)
            VALUES (new.id, new.topic_label, new.ocr_text, new.note_text);
          END;
        ''');

        await db.execute('''
          CREATE TRIGGER trg_slides_ad AFTER DELETE ON slides BEGIN
            DELETE FROM fts_slides WHERE slide_id = old.id;
          END;
        ''');

        await _createAssistantTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createAssistantTables(db);
        }
      },
    );
  }

  Future<void> _createAssistantTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        source_type INTEGER DEFAULT 0,
        page_count INTEGER DEFAULT 1,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS note_chunks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        note_id INTEGER NOT NULL,
        subject_id INTEGER NOT NULL,
        chunk_index INTEGER NOT NULL,
        page_number INTEGER,
        content TEXT NOT NULL,
        FOREIGN KEY (note_id) REFERENCES notes(id) ON DELETE CASCADE,
        FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE
      );
    ''');

    await db.execute('''
      CREATE VIRTUAL TABLE IF NOT EXISTS fts_note_chunks USING fts5(
        chunk_id UNINDEXED,
        subject_id UNINDEXED,
        content
      );
    ''');

    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS trg_chunks_ai AFTER INSERT ON note_chunks BEGIN
        INSERT INTO fts_note_chunks(chunk_id, subject_id, content)
        VALUES (new.id, new.subject_id, new.content);
      END;
    ''');

    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS trg_chunks_ad AFTER DELETE ON note_chunks BEGIN
        DELETE FROM fts_note_chunks WHERE chunk_id = old.id;
      END;
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS chat_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL,
        role INTEGER NOT NULL,
        content TEXT NOT NULL,
        citations_json TEXT DEFAULT '[]',
        is_no_answer INTEGER DEFAULT 0,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE
      );
    ''');
  }

  // ── Subject CRUD ───────────────────────────────────────────────────────────

  Future<List<Subject>> getSubjectsWithStats() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        s.*,
        COUNT(sl.id) AS slide_count,
        COALESCE(SUM(CASE WHEN sl.revision_status = 1 THEN 1 ELSE 0 END), 0) AS mastered_count
      FROM subjects s
      LEFT JOIN slides sl ON sl.subject_id = s.id
      GROUP BY s.id
      ORDER BY s.created_at ASC;
    ''');
    return rows.map(Subject.fromMap).toList();
  }

  Future<Subject> insertSubject(Subject subject) async {
    final db = await database;
    final id = await db.insert('subjects', subject.toMap());
    return subject.copyWith(id: id);
  }

  Future<void> updateSubject(Subject subject) async {
    if (subject.id == null) return;
    final db = await database;
    await db.update(
      'subjects',
      subject.toMap(),
      where: 'id = ?',
      whereArgs: [subject.id],
    );
  }

  Future<void> deleteSubject(int subjectId) async {
    final db = await database;
    await db.delete('subjects', where: 'id = ?', whereArgs: [subjectId]);
  }

  // ── Slide CRUD & Batch Reordering ──────────────────────────────────────────

  Future<List<SlideItem>> getSlidesForSubject(int subjectId) async {
    final db = await database;
    final rows = await db.query(
      'slides',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(SlideItem.fromMap).toList();
  }

  Future<int> getNextSortOrder(int subjectId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 AS next_order FROM slides WHERE subject_id = ?',
      [subjectId],
    );
    return (result.first['next_order'] as int?) ?? 0;
  }

  Future<SlideItem> insertSlide(SlideItem slide) async {
    final db = await database;
    final id = await db.insert('slides', slide.toMap());
    return slide.copyWith(id: id);
  }

  Future<void> updateSlide(SlideItem slide) async {
    if (slide.id == null) return;
    final db = await database;
    await db.update(
      'slides',
      slide.toMap(),
      where: 'id = ?',
      whereArgs: [slide.id],
    );
  }

  Future<void> deleteSlide(int slideId) async {
    final db = await database;
    await db.delete('slides', where: 'id = ?', whereArgs: [slideId]);
  }

  /// Persists custom study order in a single atomic SQLite batch transaction.
  Future<void> batchUpdateSortOrder(List<SlideItem> orderedSlides) async {
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (var i = 0; i < orderedSlides.length; i++) {
        final slide = orderedSlides[i];
        if (slide.id == null) continue;
        batch.update(
          'slides',
          {'sort_order': i},
          where: 'id = ?',
          whereArgs: [slide.id],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // ── Private Notes, Chunks & Chat History (Subject-Scoped) ──────────────────

  Future<List<NoteItem>> getNotesForSubject(int subjectId) async {
    final db = await database;
    final rows = await db.query(
      'notes',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      orderBy: 'updated_at DESC, id DESC',
    );
    return rows.map(NoteItem.fromMap).toList();
  }

  Future<NoteItem> insertNoteWithChunks({
    required NoteItem note,
    required List<({int chunkIndex, int? pageNumber, String content})> chunks,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final noteId = await txn.insert('notes', note.toMap());
      final batch = txn.batch();
      for (final c in chunks) {
        batch.insert('note_chunks', {
          'note_id': noteId,
          'subject_id': note.subjectId,
          'chunk_index': c.chunkIndex,
          'page_number': c.pageNumber,
          'content': c.content,
        });
      }
      await batch.commit(noResult: true);
      return note.copyWith(id: noteId);
    });
  }

  Future<void> updateNoteWithChunks({
    required NoteItem note,
    required List<({int chunkIndex, int? pageNumber, String content})> chunks,
  }) async {
    if (note.id == null) return;
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'notes',
        {
          'title': note.title,
          'content': note.content,
          'updated_at': note.updatedAt,
        },
        where: 'id = ? AND subject_id = ?',
        whereArgs: [note.id, note.subjectId],
      );
      await txn.delete(
        'note_chunks',
        where: 'note_id = ? AND subject_id = ?',
        whereArgs: [note.id, note.subjectId],
      );
      final batch = txn.batch();
      for (final c in chunks) {
        batch.insert('note_chunks', {
          'note_id': note.id,
          'subject_id': note.subjectId,
          'chunk_index': c.chunkIndex,
          'page_number': c.pageNumber,
          'content': c.content,
        });
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> deleteNote(int noteId, int subjectId) async {
    final db = await database;
    await db.delete(
      'notes',
      where: 'id = ? AND subject_id = ?',
      whereArgs: [noteId, subjectId],
    );
  }

  /// Returns all note, PDF, and slide-context chunks strictly scoped to [subjectId].
  Future<List<NoteChunk>> getChunksForSubject(int subjectId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        c.id,
        c.note_id,
        c.subject_id,
        c.chunk_index,
        c.page_number,
        c.content,
        n.title AS note_title,
        n.source_type AS source_type
      FROM note_chunks c
      INNER JOIN notes n ON n.id = c.note_id
      WHERE c.subject_id = ?
      ORDER BY c.note_id ASC, c.chunk_index ASC;
    ''', [subjectId]);

    final chunks = rows.map(NoteChunk.fromMap).toList();

    // Bridge Phase 1 captured slide annotations/OCR into Phase 2 RAG retrieval.
    final slideRows = await db.query(
      'slides',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      orderBy: 'sort_order ASC, id ASC',
    );

    for (var i = 0; i < slideRows.length; i++) {
      final s = SlideItem.fromMap(slideRows[i]);
      final combined = [s.topicLabel, s.noteText, s.ocrText]
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .join('. ');
      if (combined.isEmpty) continue;

      final slideChunks = RagEngine.chunkText(combined);
      final title = s.topicLabel.trim().isNotEmpty
          ? 'Slide ${i + 1}: ${s.topicLabel.trim()}'
          : 'Slide ${i + 1}';

      for (var j = 0; j < slideChunks.length; j++) {
        chunks.add(
          NoteChunk(
            id: -(s.id ?? (i + 1)) * 100 - j,
            noteId: -(s.id ?? (i + 1)),
            subjectId: subjectId,
            noteTitle: title,
            sourceType: NoteSourceType.slide,
            chunkIndex: j,
            pageNumber: i + 1,
            content: slideChunks[j],
          ),
        );
      }
    }

    return chunks;
  }

  Future<List<ChatMessage>> getChatHistory(int subjectId) async {
    final db = await database;
    final rows = await db.query(
      'chat_messages',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      orderBy: 'created_at ASC, id ASC',
    );
    return rows.map(ChatMessage.fromMap).toList();
  }

  Future<ChatMessage> insertChatMessage(ChatMessage message) async {
    final db = await database;
    final id = await db.insert('chat_messages', message.toMap());
    return ChatMessage(
      id: id,
      subjectId: message.subjectId,
      role: message.role,
      content: message.content,
      citations: message.citations,
      isNoAnswer: message.isNoAnswer,
      createdAt: message.createdAt,
    );
  }

  Future<void> clearChatHistory(int subjectId) async {
    final db = await database;
    await db.delete(
      'chat_messages',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
    );
  }

  // ── Phase 2: OCR Status, FTS5 Search & Weekly Timetable ────────────────────

  Future<List<SlideItem>> getPendingOcrSlides() async {
    final db = await database;
    final rows = await db.query(
      'slides',
      where: 'ocr_status = ?',
      whereArgs: [OcrStatus.pending.code],
      orderBy: 'captured_at DESC',
    );
    return rows.map(SlideItem.fromMap).toList();
  }

  Future<void> updateSlideOcr({
    required int slideId,
    required String ocrText,
    required OcrStatus status,
  }) async {
    final db = await database;
    await db.update(
      'slides',
      {
        'ocr_text': ocrText,
        'ocr_status': status.code,
      },
      where: 'id = ?',
      whereArgs: [slideId],
    );
  }

  /// Safe FTS5 prefix search across `topic_label`, `ocr_text`, and `note_text`.
  /// Sanitizes user queries so FTS5 operators (`*`, `"`, `:`, `OR`) never crash.
  Future<List<SlideItem>> searchSlidesFts(
    String rawQuery, {
    int? subjectId,
  }) async {
    final tokens = RegExp(r'[a-zA-Z0-9]+')
        .allMatches(rawQuery.trim())
        .map((m) => '${m.group(0)!}*')
        .toList();
    if (tokens.isEmpty) return const [];

    final ftsMatch = tokens.join(' ');
    final db = await database;

    final sql = subjectId == null
        ? '''
          SELECT s.*
          FROM slides s
          INNER JOIN fts_slides f ON f.slide_id = s.id
          WHERE fts_slides MATCH ?
          ORDER BY rank, s.sort_order ASC
          LIMIT 50;
          '''
        : '''
          SELECT s.*
          FROM slides s
          INNER JOIN fts_slides f ON f.slide_id = s.id
          WHERE fts_slides MATCH ? AND s.subject_id = ?
          ORDER BY rank, s.sort_order ASC
          LIMIT 50;
          ''';

    final rows = await db.rawQuery(
      sql,
      subjectId == null ? [ftsMatch] : [ftsMatch, subjectId],
    );
    return rows.map(SlideItem.fromMap).toList();
  }

  Future<List<TimetableSlot>> getTimetableSlots() async {
    final db = await database;
    final rows = await db.query(
      'timetable',
      orderBy: 'day_of_week ASC, start_minutes ASC',
    );
    return rows.map(TimetableSlot.fromMap).toList();
  }

  Future<TimetableSlot> insertTimetableSlot(TimetableSlot slot) async {
    final db = await database;
    final id = await db.insert('timetable', slot.toInsertMap());
    return TimetableSlot(
      id: id,
      subjectId: slot.subjectId,
      dayOfWeek: slot.dayOfWeek,
      startMinutes: slot.startMinutes,
      endMinutes: slot.endMinutes,
    );
  }

  Future<void> deleteTimetableSlot(int slotId) async {
    final db = await database;
    await db.delete('timetable', where: 'id = ?', whereArgs: [slotId]);
  }

  // ── Phase 3: Atomic Local Vault Backup & Restore ──────────────────────────

  /// Exports all SQLite tables (excluding any external secrets or API keys,
  /// which live strictly in Android Keystore via flutter_secure_storage).
  Future<Map<String, dynamic>> exportFullBackupMap() async {
    final db = await database;
    final subjects = await db.query('subjects', orderBy: 'id ASC');
    final timetable = await db.query('timetable', orderBy: 'id ASC');
    final slides = await db.query('slides', orderBy: 'id ASC');
    final notes = await db.query('notes', orderBy: 'id ASC');
    final noteChunks = await db.query('note_chunks', orderBy: 'id ASC');
    final chatMessages = await db.query('chat_messages', orderBy: 'id ASC');

    return {
      'subjects': subjects,
      'timetable': timetable,
      'slides': slides,
      'notes': notes,
      'note_chunks': noteChunks,
      'chat_messages': chatMessages,
    };
  }

  /// Replaces local SQLite tables inside a single atomic transaction after
  /// schema/Zip-Slip/Zip-Bomb validation has already succeeded.
  Future<void> restoreFullBackupMap(
    Map<String, List<Map<String, dynamic>>> validated,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('chat_messages');
      await txn.delete('note_chunks');
      await txn.delete('notes');
      await txn.delete('slides');
      await txn.delete('timetable');
      await txn.delete('subjects');
      try {
        await txn.delete('sqlite_sequence');
      } catch (_) {
        // sqlite_sequence may not exist yet on a clean database.
      }

      for (final row in validated['subjects'] ?? const []) {
        await txn.insert('subjects', row);
      }
      for (final row in validated['timetable'] ?? const []) {
        await txn.insert('timetable', row);
      }
      for (final row in validated['slides'] ?? const []) {
        await txn.insert('slides', row);
      }
      for (final row in validated['notes'] ?? const []) {
        await txn.insert('notes', row);
      }
      for (final row in validated['note_chunks'] ?? const []) {
        await txn.insert('note_chunks', row);
      }
      for (final row in validated['chat_messages'] ?? const []) {
        await txn.insert('chat_messages', row);
      }
    });
  }
}
