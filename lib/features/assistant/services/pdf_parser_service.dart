import 'dart:typed_data';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'rag_engine.dart';

class ParsedPdfResult {
  const ParsedPdfResult({
    required this.fullText,
    required this.pageCount,
    required this.chunks,
  });

  final String fullText;
  final int pageCount;
  final List<({int chunkIndex, int? pageNumber, String content})> chunks;
}

/// Validates and extracts page-numbered text chunks from local PDF bytes.
///
/// Security:
/// - Checks `%PDF-` magic bytes before instantiating the parser
/// - Enforces a 10 MB file size cap and 250-page limit (anti-DoS / OOM)
/// - Strips NUL bytes and unsafe ASCII control chars prior to SQLite FTS5 indexing
class PdfParserService {
  PdfParserService._();

  static const int maxPdfBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxPdfPages = 250;
  static const int maxTextNoteChars = 200000;

  static bool hasPdfMagicBytes(Uint8List bytes) {
    if (bytes.length < 5) return false;
    // "%PDF-"
    return bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D;
  }

  /// Strips NUL bytes and non-printable ASCII control characters while
  /// preserving standard whitespace (`\n`, `\r`, `\t`).
  static String sanitizeExtractedText(String raw) {
    return raw
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), ' ')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .trim();
  }

  static ParsedPdfResult extractPageChunks(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('Selected PDF file is empty.');
    }
    if (bytes.length > maxPdfBytes) {
      throw const FormatException('PDF exceeds 10 MB local limit.');
    }
    if (!hasPdfMagicBytes(bytes)) {
      throw const FormatException('Invalid PDF file (missing %PDF- header).');
    }

    final document = PdfDocument(inputBytes: bytes);
    try {
      final pageCount = document.pages.count;
      if (pageCount > maxPdfPages) {
        throw FormatException(
          'PDF has $pageCount pages (max $maxPdfPages pages supported locally).',
        );
      }

      final extractor = PdfTextExtractor(document);
      final fullBuffer = StringBuffer();
      final chunks = <({int chunkIndex, int? pageNumber, String content})>[];
      var runningIndex = 0;

      for (var p = 0; p < pageCount; p++) {
        final rawPageText =
            extractor.extractText(startPageIndex: p, endPageIndex: p);
        final pageText = sanitizeExtractedText(rawPageText);
        if (pageText.isEmpty) continue;

        fullBuffer.writeln('--- Page ${p + 1} ---\n$pageText\n');
        final pageChunks = RagEngine.chunkText(pageText);
        for (final content in pageChunks) {
          chunks.add((
            chunkIndex: runningIndex++,
            pageNumber: p + 1,
            content: content,
          ));
        }
      }

      if (chunks.isEmpty) {
        throw const FormatException(
          'No selectable text found in this PDF (it may be a scanned image PDF).',
        );
      }

      return ParsedPdfResult(
        fullText: fullBuffer.toString().trim(),
        pageCount: pageCount,
        chunks: chunks,
      );
    } finally {
      document.dispose();
    }
  }
}
