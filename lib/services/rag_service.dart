import 'dart:io';
import 'package:file_picker/file_picker.dart';
import '../models/jarvis_models.dart';
import 'memory_service.dart';

/// On-device RAG (Retrieval-Augmented Generation) for local files and notes.
class RagService {
  final MemoryService _memoryService;

  RagService(this._memoryService);

  /// Lets the user pick a local text/markdown/json/csv file and indexes it.
  Future<int> pickAndIndexFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'md', 'json', 'csv', 'log'],
    );
    if (files.isEmpty) return 0;

    final file = files.first;
    if (file.path == null) return 0;

    final content = await File(file.path!).readAsString();
    return indexText(sourceName: file.name, text: content);
  }

  /// Indexes raw text (e.g. a quick note or file content) into chunks.
  Future<int> indexText({
    required String sourceName,
    required String text,
    int chunkSize = 400,
  }) async {
    await _memoryService.clearKnowledgeSource(sourceName);
    final cleaned = text.trim();
    if (cleaned.isEmpty) return 0;

    int count = 0;
    for (int i = 0; i < cleaned.length; i += chunkSize) {
      final end =
          (i + chunkSize < cleaned.length) ? i + chunkSize : cleaned.length;
      final slice = cleaned.substring(i, end).trim();
      if (slice.isEmpty) continue;

      final keywords = _extractKeywords(slice).join(' ');
      await _memoryService.insertKnowledgeChunk(
        KnowledgeChunk(
          sourceName: sourceName,
          content: slice,
          keywords: keywords,
          createdAt: DateTime.now(),
        ),
      );
      count++;
    }
    return count;
  }

  /// Searches indexed local files & notes using keyword overlap scoring.
  Future<List<KnowledgeChunk>> search(String query, {int limit = 3}) async {
    final terms = _extractKeywords(query);
    if (terms.isEmpty) return [];

    final chunks = await _memoryService.getAllKnowledgeChunks();
    final scored = <MapEntry<KnowledgeChunk, int>>[];

    for (final chunk in chunks) {
      final haystack =
          '${chunk.sourceName} ${chunk.content} ${chunk.keywords}'.toLowerCase();
      int score = 0;
      for (final term in terms) {
        if (haystack.contains(term)) score++;
      }
      if (score > 0) {
        scored.add(MapEntry(chunk, score));
      }
    }

    scored.sort((a, b) => b.value.compareTo(a.value));
    return scored.take(limit).map((e) => e.key).toList();
  }

  Set<String> _extractKeywords(String text) {
    const stopWords = {
      'the', 'and', 'for', 'that', 'this', 'with', 'from', 'are', 'was',
      'were', 'have', 'has', 'had', 'not', 'but', 'what', 'when', 'where',
      'who', 'how', 'can', 'could', 'would', 'should', 'about', 'into',
    };
    return text
        .toLowerCase()
        .split(RegExp(r'\W+'))
        .where((w) => w.length > 2 && !stopWords.contains(w))
        .toSet();
  }
}
