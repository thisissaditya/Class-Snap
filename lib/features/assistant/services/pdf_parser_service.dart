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
/// Security: checks `%PDF-` magic bytes and enforces a 10 MB cap before parsing.
class PdfParserService {
  PdfParserService._();

  static const int maxPdfBytes = 10 * 1024 * 1024; // 10 MB

  static bool hasPdfMagicBytes(Uint8List bytes) {
    if (bytes.length < 5) return false;
    // "%PDF-"
    return bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D;
  }

  static ParsedPdfResult extractPageChunks(Uint8List bytes) {
    if (bytes.length > maxPdfBytes) {
      throw const FormatException('PDF exceeds 10 MB local limit.');
    }
    if (!hasPdfMagicBytes(bytes)) {
      throw const FormatException('Invalid PDF file (missing %PDF- header).');
    }

    final document = PdfDocument(inputBytes: bytes);
    try {
      final extractor = PdfTextExtractor(document);
      final pageCount = document.pages.count;
      final fullBuffer = StringBuffer();
      final chunks = <({int chunkIndex, int? pageNumber, String content})>[];
      var runningIndex = 0;

      for (var p = 0; p < pageCount; p++) {
        final pageText = extractor
            .extractText(startPageIndex: p, endPageIndex: p)
            .trim();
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
