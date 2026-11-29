import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'models/slide_item.dart';
import 'models/subject.dart';

/// Singleton SQLite + FTS5 database helper for Class Shutter.
///
/// Enforces `PRAGMA foreign_keys = ON` on every open, maintains FTS5 sync
/// triggers for offline full-text search, and provides atomic batch transactions
/// for drag-and-drop slide reordering.
class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();

  static const _dbName = 'class_shutter.db';
  static const _dbVersion = 1;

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
      },
    );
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
}
