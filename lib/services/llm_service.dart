import '../models/jarvis_models.dart';

/// Abstract interface for an on-device LLM backend (e.g., llama.cpp, Gemma).
abstract class OnDeviceLlmBackend {
  bool get isModelLoaded;
  String get modelName;
  Future<void> loadModel(String modelPath);
  Future<String> generate(String prompt);
}

/// Built-in lightweight local reasoning engine used when no GGUF/MediaPipe
/// model binary is loaded yet, or on emulators without NPU/GPU acceleration.
class LocalRuleLlmBackend implements OnDeviceLlmBackend {
  String _modelPath = 'Built-in Local Core (v1.0)';
  bool _loaded = true;

  @override
  bool get isModelLoaded => _loaded;

  @override
  String get modelName => _modelPath;

  @override
  Future<void> loadModel(String modelPath) async {
    _modelPath = modelPath;
    _loaded = true;
  }

  @override
  Future<String> generate(String prompt) async {
    // Parse structured sections from the prompt built by JarvisLlmService
    final userMatch = RegExp(r'USER:\s*(.+)$', dotAll: true).firstMatch(prompt);
    final userQuery = (userMatch?.group(1) ?? prompt).trim();
    final lower = userQuery.toLowerCase();

    final hasMemories = prompt.contains('[MEMORY]');
    final hasRag = prompt.contains('[LOCAL_KNOWLEDGE]');

    if (lower.contains('who am i') || lower.contains('my name')) {
      final nameMatch =
          RegExp(r'user_name:\s*(.+)', caseSensitive: false).firstMatch(prompt);
      if (nameMatch != null) {
        return 'You are ${nameMatch.group(1)!.trim()}, sir. I have that stored in my local memory.';
      }
      return 'I do not have your name stored yet. Tell me "My name is ..." and I will remember it locally.';
    }

    if (lower.contains('what do you remember') ||
        lower.contains('my memories')) {
      if (hasMemories) {
        final memSection = RegExp(
          r'\[MEMORY\]\n(.*?)\n\[/MEMORY\]',
          dotAll: true,
        ).firstMatch(prompt);
        if (memSection != null) {
          return 'Here is what I currently recall from on-device memory:\n${memSection.group(1)!.trim()}';
        }
      }
      return 'My local memory bank is currently empty. As we talk, I will automatically learn your preferences and facts.';
    }

    if (hasRag) {
      final ragSection = RegExp(
        r'\[LOCAL_KNOWLEDGE\]\n(.*?)\n\[/LOCAL_KNOWLEDGE\]',
        dotAll: true,
      ).firstMatch(prompt);
      if (ragSection != null) {
        return 'Based on your local files and notes:\n\n${ragSection.group(1)!.trim()}';
      }
    }

    if (lower.contains('hello') ||
        lower.contains('hi jarvis') ||
        lower == 'hi' ||
        lower == 'hey') {
      return 'At your service. All local systems are nominal. How can I assist you?';
    }

    if (lower.contains('time') || lower.contains('date')) {
      final now = DateTime.now();
      return 'The current local time is ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} on ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.';
    }

    return 'Understood: "$userQuery". I have logged this interaction to my local memory. '
        '(Tip: Load a GGUF/Gemma model in Settings for full generative on-device inference.)';
  }
}

/// Orchestrates prompt construction with memory, RAG context, and the LLM backend.
class JarvisLlmService {
  final OnDeviceLlmBackend backend;

  JarvisLlmService({OnDeviceLlmBackend? backend})
      : backend = backend ?? LocalRuleLlmBackend();

  Future<String> respond({
    required String userInput,
    required List<MemoryItem> memories,
    required List<KnowledgeChunk> knowledge,
  }) async {
    final buffer = StringBuffer();
    buffer.writeln(
      'SYSTEM: You are JARVIS, a concise, intelligent, on-device mobile AI assistant.',
    );

    if (memories.isNotEmpty) {
      buffer.writeln('[MEMORY]');
      for (final m in memories) {
        buffer.writeln('- ${m.key}: ${m.value}');
      }
      buffer.writeln('[/MEMORY]');
    }

    if (knowledge.isNotEmpty) {
      buffer.writeln('[LOCAL_KNOWLEDGE]');
      for (final k in knowledge) {
        buffer.writeln('[${k.sourceName}]: ${k.content}');
      }
      buffer.writeln('[/LOCAL_KNOWLEDGE]');
    }

    buffer.writeln('USER: $userInput');
    return backend.generate(buffer.toString());
  }
}
