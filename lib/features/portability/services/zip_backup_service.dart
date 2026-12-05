import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/db_helper.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/storage/local_file_service.dart';
import 'pdf_export_service.dart';

class DecodedBackupPackage {
  const DecodedBackupPackage({
    required this.manifest,
    required this.database,
    required this.vaultFiles,
  });

  final Map<String, dynamic> manifest;
  final Map<String, List<Map<String, dynamic>>> database;
  final Map<String, Uint8List> vaultFiles;

  int get subjectCount => database['subjects']?.length ?? 0;
  int get slideCount => database['slides']?.length ?? 0;
  int get noteCount => database['notes']?.length ?? 0;
  int get vaultFileCount => vaultFiles.length;
}

/// Hardened local `.zip` Vault Backup & Restore service.
///
/// Security guarantees:
/// - **Zero secret leakage:** BYOK keys stay isolated in Android Keystore and
///   are never included in `manifest.json` or `database.json`.
/// - **Zip-Slip defense:** Rejects `\`, leading `/`, drive prefixes (`C:`), NUL
///   bytes, `.`/`..` traversal segments, symbolic/hard links, and any target
///   escaping `app_vault/`.
/// - **Zip-Bomb defense:** Enforces compressed input cap, entry count cap,
///   per-entry cap, and running actual-decompressed byte ceiling.
/// - **Atomic restore:** Validates everything before staging files and executing
///   an all-or-nothing SQLite transaction.
class ZipBackupService {
  ZipBackupService._();

  static const int currentFormatVersion = 1;
  static const int supportedSchemaVersion = 2;

  static const int defaultMaxZipInputBytes = 150 * 1024 * 1024; // 150 MB
  static const int defaultMaxJsonEntryBytes = 25 * 1024 * 1024; // 25 MB
  static const int defaultMaxEntryBytes = 50 * 1024 * 1024; // 50 MB
  static const int defaultMaxTotalUncompressedBytes = 250 * 1024 * 1024; // 250 MB
  static const int defaultMaxArchiveEntries = 5000;

  /// Normalizes and validates an archive entry path against Zip-Slip patterns.
  static String normalizeAndValidateEntryPath(
    String rawPath, {
    bool allowDirectoryTrailingSlash = false,
  }) {
    if (rawPath.isEmpty) {
      throw const FormatException('Zip archive contains an empty entry path.');
    }
    if (rawPath.contains('\x00') ||
        RegExp(r'[\x00-\x1F\x7F]').hasMatch(rawPath)) {
      throw const FormatException('Zip archive path contains control chars.');
    }
    if (rawPath.contains('\\')) {
      throw FormatException(
        'Unsafe backslash path in archive rejected: $rawPath',
      );
    }
    if (rawPath.startsWith('/') || RegExp(r'^[a-zA-Z]:').hasMatch(rawPath)) {
      throw FormatException(
        'Absolute path in archive rejected (Zip-Slip guard): $rawPath',
      );
    }

    var trimmed = rawPath;
    if (allowDirectoryTrailingSlash && trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
      if (trimmed.isEmpty) {
        throw const FormatException('Invalid root directory entry in archive.');
      }
    }

    final segments = trimmed.split('/');
    for (final seg in segments) {
      if (seg.isEmpty || seg == '.' || seg == '..') {
        throw FormatException(
          'Unsafe traversal segment in archive rejected (Zip-Slip guard): $rawPath',
        );
      }
    }

    final normalized = p.posix.normalize(trimmed);
    if (normalized.isEmpty ||
        normalized == '.' ||
        normalized.startsWith('/') ||
        normalized == '..' ||
        normalized.startsWith('../') ||
        normalized.contains('/../')) {
      throw FormatException(
        'Normalized archive path escaped root (Zip-Slip guard): $rawPath',
      );
    }
    return normalized;
  }

  /// Validates a stored SQLite relative asset path (`image_rel_path` /
  /// `audio_rel_path`) or safe browser session `blob:` / `data:` media URI.
  static String validateStoredAssetRelPath(
    String rawPath, {
    required String fieldName,
  }) {
    if (rawPath.isEmpty) {
      throw FormatException('Backup field "$fieldName" cannot be empty.');
    }
    if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(rawPath)) {
      throw FormatException('Malformed control char in "$fieldName".');
    }

    // Safe Web camera/mic session blob URIs (e.g. blob:http://localhost:8080/<uuid>)
    if (rawPath.startsWith('blob:http://') ||
        rawPath.startsWith('blob:https://')) {
      if (rawPath.length > 512 ||
          rawPath.contains('..') ||
          RegExp(r'\s').hasMatch(rawPath)) {
        throw FormatException('Malformed blob URI in "$fieldName".');
      }
      return rawPath;
    }

    // Safe inline Web image/audio data URIs imported via FilePicker
    if (rawPath.startsWith('data:image/') ||
        rawPath.startsWith('data:audio/')) {
      if (rawPath.length > 20 * 1024 * 1024 || rawPath.contains('..')) {
        throw FormatException('Data URI exceeds safety limit in "$fieldName".');
      }
      return rawPath;
    }

    if (rawPath.startsWith('demo://')) {
      if (rawPath.length > 256) {
        throw FormatException('Malformed demo asset URI in "$fieldName".');
      }
      return rawPath;
    }
    return normalizeAndValidateEntryPath(rawPath);
  }

  /// Builds `.zip` bytes containing `manifest.json`, `database.json`, and
  /// `app_vault/<relPath>` assets. Never includes BYOK secrets.
  static Uint8List buildBackupZipBytes({
    required Map<String, dynamic> databaseMap,
    Map<String, Uint8List> vaultFiles = const {},
    DateTime? exportedAt,
  }) {
    final validatedDb = validateDatabasePayload(databaseMap);
    final timestamp = (exportedAt ?? DateTime.now().toUtc()).toIso8601String();

    final safeVaultFiles = <String, Uint8List>{};
    for (final entry in vaultFiles.entries) {
      final safeRel = normalizeAndValidateEntryPath(entry.key);
      safeVaultFiles[safeRel] = entry.value;
    }

    final manifest = <String, dynamic>{
      'app': 'Class Snap',
      'formatVersion': currentFormatVersion,
      'schemaVersion': supportedSchemaVersion,
      'exportedAt': timestamp,
      'includesByokSecrets': false,
      'counts': <String, int>{
        'subjects': validatedDb['subjects']!.length,
        'timetable': validatedDb['timetable']!.length,
        'slides': validatedDb['slides']!.length,
        'notes': validatedDb['notes']!.length,
        'note_chunks': validatedDb['note_chunks']!.length,
        'chat_messages': validatedDb['chat_messages']!.length,
        'vault_files': safeVaultFiles.length,
      },
    };

    final archive = Archive();
    archive.addFile(
      ArchiveFile.string('manifest.json', jsonEncode(manifest)),
    );
    archive.addFile(
      ArchiveFile.string('database.json', jsonEncode(validatedDb)),
    );

    final sortedPaths = safeVaultFiles.keys.toList()..sort();
    for (final relPath in sortedPaths) {
      archive.addFile(
        ArchiveFile.bytes('app_vault/$relPath', safeVaultFiles[relPath]!),
      );
    }

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  /// Decodes and validates a backup `.zip` buffer before any disk or DB write.
  static DecodedBackupPackage decodeAndValidateBackupZip(
    Uint8List zipBytes, {
    int maxZipInputBytes = defaultMaxZipInputBytes,
    int maxJsonEntryBytes = defaultMaxJsonEntryBytes,
    int maxEntryBytes = defaultMaxEntryBytes,
    int maxTotalUncompressedBytes = defaultMaxTotalUncompressedBytes,
    int maxArchiveEntries = defaultMaxArchiveEntries,
  }) {
    if (zipBytes.isEmpty) {
      throw const FormatException('Selected backup ZIP file is empty.');
    }
    if (zipBytes.length > maxZipInputBytes) {
      throw FormatException(
        'Backup ZIP exceeds ${(maxZipInputBytes / (1024 * 1024)).round()} MB limit.',
      );
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes, verify: true);
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('Invalid or corrupted ZIP backup: $e');
    }

    if (archive.length > maxArchiveEntries) {
      throw FormatException(
        'Zip-Bomb guard triggered: too many entries (${archive.length} > $maxArchiveEntries).',
      );
    }

    Map<String, dynamic>? manifest;
    Map<String, List<Map<String, dynamic>>>? database;
    final vaultFiles = <String, Uint8List>{};
    final unexpectedEntries = <String>[];
    var runningUncompressed = 0;

    for (final file in archive) {
      if (file.isSymbolicLink || file.isHardLink) {
        throw FormatException(
          'Symbolic/hard links in backup archives are rejected: ${file.name}',
        );
      }

      final normalizedPath = normalizeAndValidateEntryPath(
        file.name,
        allowDirectoryTrailingSlash: !file.isFile,
      );

      if (!file.isFile) continue;

      if (file.size < 0 || file.size > maxEntryBytes) {
        throw FormatException(
          'Zip-Bomb guard triggered: entry "$normalizedPath" exceeds per-file limit.',
        );
      }
      if (runningUncompressed + file.size > maxTotalUncompressedBytes) {
        throw const FormatException(
          'Zip-Bomb guard triggered: declared uncompressed size exceeds safe cap.',
        );
      }

      final decompressed = file.readBytes() ?? Uint8List(0);
      if (decompressed.length > maxEntryBytes) {
        throw FormatException(
          'Zip-Bomb guard triggered: actual size of "$normalizedPath" exceeds limit.',
        );
      }
      runningUncompressed += decompressed.length;
      if (runningUncompressed > maxTotalUncompressedBytes) {
        throw const FormatException(
          'Zip-Bomb guard triggered: total decompressed size exceeds safe cap.',
        );
      }

      if (normalizedPath == 'manifest.json') {
        if (decompressed.length > maxJsonEntryBytes) {
          throw const FormatException('manifest.json exceeds JSON size limit.');
        }
        manifest = _validateManifestJson(utf8.decode(decompressed));
      } else if (normalizedPath == 'database.json') {
        if (decompressed.length > maxJsonEntryBytes) {
          throw const FormatException('database.json exceeds JSON size limit.');
        }
        final decodedJson = jsonDecode(utf8.decode(decompressed));
        database = validateDatabasePayload(decodedJson);
      } else if (normalizedPath.startsWith('app_vault/')) {
        if (!p.posix.isWithin('app_vault', normalizedPath)) {
          throw FormatException(
            'Vault entry escaped app_vault/ root: $normalizedPath',
          );
        }
        final relPath = p.posix.relative(normalizedPath, from: 'app_vault');
        final safeRel = normalizeAndValidateEntryPath(relPath);
        vaultFiles[safeRel] = decompressed;
      } else {
        unexpectedEntries.add(normalizedPath);
      }
    }

    if (manifest == null || database == null) {
      throw const FormatException(
        'Not a valid Class Snap backup (.zip). Please select an archive exported from Class Snap.',
      );
    }

    if (unexpectedEntries.isNotEmpty) {
      throw FormatException(
        'Unexpected entry "${unexpectedEntries.first}" rejected by backup allowlist.',
      );
    }

    return DecodedBackupPackage(
      manifest: manifest,
      database: database,
      vaultFiles: vaultFiles,
    );
  }

  static Map<String, dynamic> _validateManifestJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('manifest.json must be a JSON object.');
    }
    if (decoded['app'] != 'Class Snap') {
      throw const FormatException('Archive is not a Class Snap backup.');
    }
    final formatVersion = decoded['formatVersion'];
    final schemaVersion = decoded['schemaVersion'];
    if (formatVersion is! int || formatVersion != currentFormatVersion) {
      throw FormatException('Unsupported backup format version: $formatVersion');
    }
    if (schemaVersion is! int ||
        schemaVersion < 1 ||
        schemaVersion > supportedSchemaVersion) {
      throw FormatException('Unsupported database schema version: $schemaVersion');
    }
    return decoded;
  }

  /// Validates and strictly allowlists every table and column for SQLite restore.
  static Map<String, List<Map<String, dynamic>>> validateDatabasePayload(
    dynamic rawDb,
  ) {
    if (rawDb is! Map) {
      throw const FormatException('database.json must be a JSON object.');
    }

    int reqInt(Map row, String key) {
      final v = row[key];
      if (v is int) return v;
      throw FormatException('Invalid integer field "$key" in backup.');
    }

    int? optInt(Map row, String key) {
      final v = row[key];
      if (v == null) return null;
      if (v is int) return v;
      throw FormatException('Invalid nullable integer field "$key" in backup.');
    }

    String reqStr(Map row, String key, {bool allowEmpty = true}) {
      final v = row[key];
      if (v is! String) {
        throw FormatException('Invalid string field "$key" in backup.');
      }
      if (!allowEmpty && v.trim().isEmpty) {
        throw FormatException('Required field "$key" cannot be empty.');
      }
      return v;
    }

    String? optStr(Map row, String key) {
      final v = row[key];
      if (v == null) return null;
      if (v is String) return v;
      throw FormatException('Invalid nullable string field "$key" in backup.');
    }

    List<Map<String, dynamic>> readRows(String key) {
      final list = rawDb[key];
      if (list == null) return const [];
      if (list is! List) {
        throw FormatException('Table "$key" must be a JSON array.');
      }
      return list.map((e) {
        if (e is! Map) {
          throw FormatException('Row in "$key" must be a JSON object.');
        }
        return Map<String, dynamic>.from(e);
      }).toList();
    }

    final subjectIds = <int>{};
    final subjectsOut = <Map<String, dynamic>>[];
    for (final row in readRows('subjects')) {
      final id = reqInt(row, 'id');
      if (!subjectIds.add(id)) {
        throw FormatException('Duplicate subject id $id in backup.');
      }
      subjectsOut.add({
        'id': id,
        'name': reqStr(row, 'name', allowEmpty: false),
        'color_hex': reqStr(row, 'color_hex', allowEmpty: false),
        'icon_key': optStr(row, 'icon_key') ?? 'book',
        'created_at': reqInt(row, 'created_at'),
      });
    }

    final timetableOut = <Map<String, dynamic>>[];
    for (final row in readRows('timetable')) {
      final id = reqInt(row, 'id');
      final subjectId = reqInt(row, 'subject_id');
      if (!subjectIds.contains(subjectId)) {
        throw FormatException(
          'Timetable slot $id references missing subject $subjectId.',
        );
      }
      timetableOut.add({
        'id': id,
        'subject_id': subjectId,
        'day_of_week': reqInt(row, 'day_of_week').clamp(1, 7),
        'start_minutes': reqInt(row, 'start_minutes').clamp(0, 1439),
        'end_minutes': reqInt(row, 'end_minutes').clamp(1, 1440),
      });
    }

    final slidesOut = <Map<String, dynamic>>[];
    for (final row in readRows('slides')) {
      final id = reqInt(row, 'id');
      final subjectId = reqInt(row, 'subject_id');
      if (!subjectIds.contains(subjectId)) {
        throw FormatException(
          'Slide $id references missing subject $subjectId.',
        );
      }
      final imageRelPath = validateStoredAssetRelPath(
        reqStr(row, 'image_rel_path', allowEmpty: false),
        fieldName: 'slides.image_rel_path',
      );
      final rawAudio = optStr(row, 'audio_rel_path');
      final audioRelPath = (rawAudio == null || rawAudio.isEmpty)
          ? null
          : validateStoredAssetRelPath(
              rawAudio,
              fieldName: 'slides.audio_rel_path',
            );

      slidesOut.add({
        'id': id,
        'subject_id': subjectId,
        'topic_label': optStr(row, 'topic_label') ?? '',
        'image_rel_path': imageRelPath,
        'sort_order': reqInt(row, 'sort_order'),
        'ocr_text': optStr(row, 'ocr_text') ?? '',
        'ocr_status': (optInt(row, 'ocr_status') ?? 0).clamp(0, 2),
        'revision_status': (optInt(row, 'revision_status') ?? 0).clamp(0, 2),
        'note_text': optStr(row, 'note_text') ?? '',
        'audio_rel_path': audioRelPath,
        'captured_at': reqInt(row, 'captured_at'),
      });
    }

    final noteIds = <int>{};
    final notesOut = <Map<String, dynamic>>[];
    for (final row in readRows('notes')) {
      final id = reqInt(row, 'id');
      final subjectId = reqInt(row, 'subject_id');
      if (!subjectIds.contains(subjectId)) {
        throw FormatException('Note $id references missing subject $subjectId.');
      }
      if (!noteIds.add(id)) {
        throw FormatException('Duplicate note id $id in backup.');
      }
      notesOut.add({
        'id': id,
        'subject_id': subjectId,
        'title': reqStr(row, 'title', allowEmpty: false),
        'content': optStr(row, 'content') ?? '',
        'source_type': (optInt(row, 'source_type') ?? 0).clamp(0, 2),
        'page_count': (optInt(row, 'page_count') ?? 1).clamp(1, 5000),
        'created_at': reqInt(row, 'created_at'),
        'updated_at': reqInt(row, 'updated_at'),
      });
    }

    final chunksOut = <Map<String, dynamic>>[];
    for (final row in readRows('note_chunks')) {
      final id = reqInt(row, 'id');
      final noteId = reqInt(row, 'note_id');
      final subjectId = reqInt(row, 'subject_id');
      if (!noteIds.contains(noteId) || !subjectIds.contains(subjectId)) {
        throw FormatException(
          'Note chunk $id references missing note $noteId or subject $subjectId.',
        );
      }
      chunksOut.add({
        'id': id,
        'note_id': noteId,
        'subject_id': subjectId,
        'chunk_index': reqInt(row, 'chunk_index'),
        'page_number': optInt(row, 'page_number'),
        'content': optStr(row, 'content') ?? '',
      });
    }

    final messagesOut = <Map<String, dynamic>>[];
    for (final row in readRows('chat_messages')) {
      final id = reqInt(row, 'id');
      final subjectId = reqInt(row, 'subject_id');
      if (!subjectIds.contains(subjectId)) {
        throw FormatException(
          'Chat message $id references missing subject $subjectId.',
        );
      }
      messagesOut.add({
        'id': id,
        'subject_id': subjectId,
        'role': reqInt(row, 'role').clamp(0, 2),
        'content': optStr(row, 'content') ?? '',
        'citations_json': optStr(row, 'citations_json') ?? '[]',
        'is_no_answer': (optInt(row, 'is_no_answer') ?? 0).clamp(0, 1),
        'created_at': reqInt(row, 'created_at'),
      });
    }

    return {
      'subjects': subjectsOut,
      'timetable': timetableOut,
      'slides': slidesOut,
      'notes': notesOut,
      'note_chunks': chunksOut,
      'chat_messages': messagesOut,
    };
  }

  /// Collects local SQLite tables + `app_vault/` files (native) or preview map
  /// (Web) and saves a portable `.zip` archive via FilePicker.
  static Future<({Uri? savedUri, int zipBytesLength, int assetCount})>
      exportVaultZip({
    Future<Map<String, dynamic>> Function()? webDatabaseBuilder,
  }) async {
    final Map<String, dynamic> dbMap;
    final vaultFiles = <String, Uint8List>{};

    if (kIsWeb) {
      dbMap = webDatabaseBuilder != null
          ? await webDatabaseBuilder()
          : const <String, dynamic>{
              'subjects': [],
              'timetable': [],
              'slides': [],
              'notes': [],
              'note_chunks': [],
              'chat_messages': [],
            };
    } else {
      dbMap = await DbHelper.instance.exportFullBackupMap();
      final vaultDir = await LocalFileService.instance.vaultDirectory;
      final vaultRoot = p.canonicalize(vaultDir.path);
      if (await vaultDir.exists()) {
        await for (final entity
            in vaultDir.list(recursive: true, followLinks: false)) {
          if (entity is! File) continue;
          final canonical = p.canonicalize(entity.path);
          if (!p.isWithin(vaultRoot, canonical)) continue;
          final relNative = p.relative(canonical, from: vaultRoot);
          final relPosix = p.posix.joinAll(p.split(relNative));
          final safeRel = normalizeAndValidateEntryPath(relPosix);
          vaultFiles[safeRel] = await entity.readAsBytes();
        }
      }
    }

    final zipBytes = buildBackupZipBytes(
      databaseMap: dbMap,
      vaultFiles: vaultFiles,
    );
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final fileName = PdfExportService.sanitizeFileName(
      'class_snap_vault_$stamp',
      extension: 'zip',
    );

    final savedUri = await PdfExportService.saveExportBytes(
      bytes: zipBytes,
      fileName: fileName,
      mimeType: 'application/zip',
      dialogTitle: 'Save Offline Vault Backup (.zip)',
    );

    return (
      savedUri: savedUri,
      zipBytesLength: zipBytes.length,
      assetCount: vaultFiles.length,
    );
  }

  /// Opens `.zip` picker, validates against Zip-Slip / Zip-Bomb / schema rules,
  /// and atomically restores local SQLite + `app_vault/` on native platforms.
  static Future<DecodedBackupPackage?> pickAndRestoreVaultZip({
    Future<void> Function(DecodedBackupPackage pkg)? onWebPreviewRestore,
  }) async {
    await PermissionService.instance.ensureStoragePermission();
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    if (files.isEmpty) return null;

    final picked = files.first;
    final zipBytes = (!kIsWeb && picked.path != null)
        ? await File(picked.path!).readAsBytes()
        : await picked.readAsBytes();
    final package = decodeAndValidateBackupZip(zipBytes);

    if (kIsWeb) {
      if (onWebPreviewRestore != null) {
        await onWebPreviewRestore(package);
      }
      return package;
    }

    await _restoreNativeVaultAtomically(package);
    return package;
  }

  static Future<void> _restoreNativeVaultAtomically(
    DecodedBackupPackage package,
  ) async {
    final vaultDir = await LocalFileService.instance.vaultDirectory;
    final parentDir = vaultDir.parent;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final stageDir = Directory(p.join(parentDir.path, 'app_vault_stage_$stamp'));
    final oldDir = Directory(p.join(parentDir.path, 'app_vault_old_$stamp'));

    await stageDir.create(recursive: true);
    final stageRoot = p.canonicalize(stageDir.path);

    try {
      for (final entry in package.vaultFiles.entries) {
        final targetPath = p.joinAll([stageRoot, ...p.posix.split(entry.key)]);
        final canonicalTarget = p.canonicalize(targetPath);
        if (!p.isWithin(stageRoot, canonicalTarget)) {
          throw FormatException(
            'Staging path escaped sandbox boundary: ${entry.key}',
          );
        }
        final outFile = File(canonicalTarget);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(entry.value, flush: true);
      }

      // Atomic SQLite replacement happens before promoting staged media.
      await DbHelper.instance.restoreFullBackupMap(package.database);

      if (await vaultDir.exists()) {
        await vaultDir.rename(oldDir.path);
      }
      try {
        await stageDir.rename(vaultDir.path);
      } catch (renameErr) {
        // Attempt rollback of original vault directory on filesystem failure.
        if (await oldDir.exists() && !await vaultDir.exists()) {
          await oldDir.rename(vaultDir.path);
        }
        rethrow;
      }

      if (await oldDir.exists()) {
        await oldDir.delete(recursive: true);
      }
    } finally {
      if (await stageDir.exists()) {
        try {
          await stageDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }
}
