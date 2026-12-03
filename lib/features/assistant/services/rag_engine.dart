import 'dart:math' as math;
import '../../../core/database/models/note_item.dart';

/// Result of an on-device RAG retrieval query.
class RagRetrievalResult {
  const RagRetrievalResult({
    required this.sources,
    required this.isNoAnswer,
    required this.topScore,
    required this.extractiveSummary,
  });

  final List<SourceReference> sources;
  final bool isNoAnswer;
  final double topScore;
  final String extractiveSummary;
}

/// Pure-Dart, 100% on-device Chunking + BM25 Retrieval Engine.
///
/// - Enforces **subject-scoped retrieval** (only chunks matching `subjectId`).
/// - Enforces a **deterministic No-Answer Gate** when no passage meets
///   [minRelevanceScore], preventing hallucinations and saving optional AI quota.
/// - Includes lightweight plural normalization and exact phrase/title boosts.
class RagEngine {
  RagEngine._();

  /// Minimum normalized BM25/coverage score required to answer.
  static const double minRelevanceScore = 0.16;

  static const Set<String> _stopWords = {
    'a', 'an', 'the', 'is', 'are', 'was', 'were', 'be', 'been', 'being',
    'in', 'on', 'at', 'to', 'for', 'of', 'with', 'by', 'from', 'as', 'into',
    'and', 'or', 'but', 'if', 'then', 'else', 'when', 'where', 'why', 'how',
    'what', 'which', 'who', 'whom', 'this', 'that', 'these', 'those', 'it',
    'its', 'can', 'could', 'should', 'would', 'will', 'do', 'does', 'did',
    'have', 'has', 'had', 'not', 'no', 'yes', 'about', 'explain', 'define',
    'tell', 'me', 'my', 'your', 'our', 'notes', 'note', 'please',
  };

  static const Set<String> _preserveTrailingS = {
    'process', 'access', 'address', 'status', 'dbms', 'rtos', 'bios',
    'cmos', 'https', 'class', 'loss', 'less', 'bus', 'pass', 'miss',
  };

  /// Splits raw note text into overlapping chunks (~450 chars, 80-char overlap)
  /// aligned to sentence/whitespace boundaries where possible.
  static List<String> chunkText(
    String rawText, {
    int chunkSize = 450,
    int overlap = 80,
  }) {
    final normalized = rawText.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) return const [];
    if (normalized.length <= chunkSize) return [normalized];

    final chunks = <String>[];
    var start = 0;

    while (start < normalized.length) {
      var end = math.min(start + chunkSize, normalized.length);
      if (end < normalized.length) {
        final periodIdx = normalized.lastIndexOf('. ', end);
        final spaceIdx = normalized.lastIndexOf(' ', end);
        if (periodIdx > start + (chunkSize ~/ 2)) {
          end = periodIdx + 1;
        } else if (spaceIdx > start + (chunkSize ~/ 2)) {
          end = spaceIdx;
        }
      }

      final slice = normalized.substring(start, end).trim();
      if (slice.isNotEmpty) {
        chunks.add(slice);
      }

      if (end >= normalized.length) break;
      final nextStart = end - overlap;
      start = nextStart > start ? nextStart : end;
    }

    return chunks;
  }

  static String _normalizeToken(String token) {
    if (token.length > 5 && token.endsWith('ies')) {
      return '${token.substring(0, token.length - 3)}y';
    }
    if (token.length > 4 &&
        token.endsWith('s') &&
        !token.endsWith('ss') &&
        !_preserveTrailingS.contains(token)) {
      return token.substring(0, token.length - 1);
    }
    return token;
  }

  /// Tokenizes text into normalized lowercase terms, stripping stop words and
  /// simple English plurals without mutating CS acronyms.
  static List<String> tokenize(String text) {
    final matches = RegExp(r'[a-z0-9]+').allMatches(text.toLowerCase());
    final tokens = <String>[];
    for (final m in matches) {
      final raw = m.group(0)!;
      if (raw.length < 2 || _stopWords.contains(raw)) continue;
      final norm = _normalizeToken(raw);
      if (!_stopWords.contains(norm)) {
        tokens.add(norm);
      }
    }
    return tokens;
  }

  /// Retrieves top supporting passages strictly scoped to [subjectId].
  static RagRetrievalResult retrieve({
    required String query,
    required int subjectId,
    required List<NoteChunk> subjectChunks,
    int topK = 4,
  }) {
    // Enforce user/subject scoping even at the in-memory engine boundary.
    final scopedChunks = subjectChunks
        .where((c) => c.subjectId == subjectId && c.content.trim().isNotEmpty)
        .toList();
    final queryTokens = tokenize(query);

    if (scopedChunks.isEmpty || queryTokens.isEmpty) {
      return const RagRetrievalResult(
        sources: [],
        isNoAnswer: true,
        topScore: 0.0,
        extractiveSummary:
            'Not found in your notes for this subject. Add a note or upload a PDF, or rephrase using terms from your lecture slides.',
      );
    }

    // Compute document frequencies across scoped chunks for IDF weighting.
    final docTokensList = <List<String>>[];
    final titleTokensList = <Set<String>>[];
    final df = <String, int>{};
    var totalLength = 0;

    for (final chunk in scopedChunks) {
      final titleTokens = tokenize(chunk.noteTitle).toSet();
      final bodyTokens = tokenize(chunk.content);
      final combined = [...titleTokens, ...bodyTokens];
      titleTokensList.add(titleTokens);
      docTokensList.add(combined);
      totalLength += combined.length;
      for (final unique in combined.toSet()) {
        df[unique] = (df[unique] ?? 0) + 1;
      }
    }

    final avgDl = totalLength / scopedChunks.length;
    final nDocs = scopedChunks.length;
    const k1 = 1.5;
    const b = 0.75;

    final scored = <({NoteChunk chunk, double score})>[];
    final uniqueQueryTerms = queryTokens.toSet();
    final cleanQueryPhrase = queryTokens.join(' ');

    for (var i = 0; i < scopedChunks.length; i++) {
      final docTokens = docTokensList[i];
      if (docTokens.isEmpty) continue;

      final tf = <String, int>{};
      for (final t in docTokens) {
        tf[t] = (tf[t] ?? 0) + 1;
      }

      var bm25 = 0.0;
      var matchedTerms = 0;
      var titleHits = 0;

      for (final q in uniqueQueryTerms) {
        if (titleTokensList[i].contains(q)) titleHits++;
        final freq = tf[q] ?? 0;
        if (freq == 0) continue;
        matchedTerms++;
        final docFreq = df[q] ?? 0;
        final idf = math.log((nDocs - docFreq + 0.5) / (docFreq + 0.5) + 1.0);
        final denom =
            freq + k1 * (1 - b + b * (docTokens.length / math.max(avgDl, 1.0)));
        bm25 += idf * ((freq * (k1 + 1)) / denom);
      }

      if (matchedTerms == 0) continue;

      final coverage = matchedTerms / uniqueQueryTerms.length;
      var normalizedScore =
          (0.62 * coverage) + (0.33 * (1.0 - math.exp(-bm25 / 3.0)));

      // Small boost for exact adjacent query term sequence and title alignment
      if (queryTokens.length >= 2 &&
          docTokens.join(' ').contains(cleanQueryPhrase)) {
        normalizedScore += 0.08;
      }
      if (titleHits > 0) {
        normalizedScore += 0.05 * (titleHits / uniqueQueryTerms.length);
      }

      scored.add((
        chunk: scopedChunks[i],
        score: math.min(1.0, normalizedScore),
      ));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));

    if (scored.isEmpty || scored.first.score < minRelevanceScore) {
      return RagRetrievalResult(
        sources: const [],
        isNoAnswer: true,
        topScore: scored.isEmpty ? 0.0 : scored.first.score,
        extractiveSummary:
            'Not found in your notes for this subject. No passage matched closely enough to answer reliably.',
      );
    }

    final topResults = scored
        .where((e) => e.score >= minRelevanceScore * 0.75)
        .take(topK)
        .toList();

    final sources = topResults
        .map(
          (item) => SourceReference(
            chunkId: item.chunk.id,
            noteId: item.chunk.noteId,
            noteTitle: item.chunk.noteTitle,
            sourceType: item.chunk.sourceType,
            chunkIndex: item.chunk.chunkIndex,
            pageNumber: item.chunk.pageNumber,
            excerpt: item.chunk.content,
            score: double.parse(item.score.toStringAsFixed(2)),
          ),
        )
        .toList();

    final summaryBuffer = StringBuffer()
      ..writeln('Found ${sources.length} supporting passage(s) in your notes:\n');
    for (var i = 0; i < sources.length; i++) {
      final s = sources[i];
      summaryBuffer.writeln(
        '[${i + 1}] ${s.noteTitle} (${s.locationLabel}):\n"${s.excerpt}"\n',
      );
    }

    return RagRetrievalResult(
      sources: sources,
      isNoAnswer: false,
      topScore: scored.first.score,
      extractiveSummary: summaryBuffer.toString().trim(),
    );
  }
}
