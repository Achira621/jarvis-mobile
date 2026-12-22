import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/jarvis_models.dart';

/// Abstract interface for an LLM backend (local Ollama, cloud OpenAI/Groq, or offline).
abstract class OnDeviceLlmBackend {
  bool get isModelLoaded;
  String get modelName;
  Future<void> loadModel(String modelPath);
  Future<String> generate(String prompt);
}

/// Connects to any OpenAI-compatible chat completions endpoint:
/// - Local Ollama: http://192.168.x.x:11434/v1/chat/completions
/// - Groq (free/fast): https://api.groq.com/openai/v1/chat/completions
/// - OpenAI: https://api.openai.com/v1/chat/completions
class OpenAiCompatibleBackend implements OnDeviceLlmBackend {
  final String endpointUrl;
  final String apiKey;
  final String model;

  OpenAiCompatibleBackend({
    required this.endpointUrl,
    required this.apiKey,
    required this.model,
  });

  @override
  bool get isModelLoaded => endpointUrl.isNotEmpty;

  @override
  String get modelName => model;

  @override
  Future<void> loadModel(String modelPath) async {}

  @override
  Future<String> generate(String prompt) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (apiKey.trim().isNotEmpty) 'Authorization': 'Bearer ${apiKey.trim()}',
    };

    final body = jsonEncode({
      'model': model,
      'messages': [
        {
          'role': 'system',
          'content':
              'You are J.A.R.V.I.S., Tony Stark\'s intelligent AI assistant. '
                  'Be concise, witty, proactive, and helpful. '
                  'When the user wants a device action, include ONE action tag at the end of your reply:\n'
                  '[[ACTION:CALL|<phone_number>]]\n'
                  '[[ACTION:SMS|<phone_number>|<message>]]\n'
                  '[[ACTION:EMAIL|<email>|<subject>]]\n'
                  '[[ACTION:SEARCH|<query>]]\n'
                  '[[ACTION:YOUTUBE|<query>]]\n'
                  '[[ACTION:MAPS|<place>]]\n'
                  '[[ACTION:SETTINGS]]',
        },
        {'role': 'user', 'content': prompt},
      ],
      'temperature': 0.7,
      'max_tokens': 400,
    });

    final response = await http
        .post(Uri.parse(endpointUrl), headers: headers, body: body)
        .timeout(const Duration(seconds: 25));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final choices = data['choices'] as List<dynamic>?;
      if (choices != null && choices.isNotEmpty) {
        final msg = choices.first['message'] as Map<String, dynamic>?;
        final content = msg?['content'] as String?;
        if (content != null && content.trim().isNotEmpty) {
          return content.trim();
        }
      }
    }
    throw Exception('LLM API error ${response.statusCode}: ${response.body}');
  }
}

/// Built-in offline reasoning engine when no external/local LLM endpoint is configured.
class LocalRuleLlmBackend implements OnDeviceLlmBackend {
  String _modelPath = 'Offline Core (Configure Brain in Settings)';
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
    final userMatch = RegExp(r'USER:\s*(.+)$', dotAll: true).firstMatch(prompt);
    final userQuery = (userMatch?.group(1) ?? prompt).trim();
    final lower = userQuery.toLowerCase();

    final hasMemories = prompt.contains('[MEMORY]');
    final hasRag = prompt.contains('[LOCAL_KNOWLEDGE]');

    if (lower.contains('who am i') || lower.contains('my name')) {
      final nameMatch =
          RegExp(r'user_name:\s*(.+)', caseSensitive: false).firstMatch(prompt);
      if (nameMatch != null) {
        return 'You are ${nameMatch.group(1)!.trim()}, sir. All systems are calibrated to your profile.';
      }
      return 'I do not have your name on file yet, sir. Tell me "My name is ..." and I will remember it.';
    }

    if (lower.contains('what do you remember') ||
        lower.contains('my memories')) {
      if (hasMemories) {
        final memSection = RegExp(
          r'\[MEMORY\]\n(.*?)\n\[/MEMORY\]',
          dotAll: true,
        ).firstMatch(prompt);
        if (memSection != null) {
          return 'Here is what I currently recall from my memory banks, sir:\n${memSection.group(1)!.trim()}';
        }
      }
      return 'My memory banks are currently clear, sir.';
    }

    if (hasRag) {
      final ragSection = RegExp(
        r'\[LOCAL_KNOWLEDGE\]\n(.*?)\n\[/LOCAL_KNOWLEDGE\]',
        dotAll: true,
      ).firstMatch(prompt);
      if (ragSection != null) {
        return 'From your local files, sir:\n\n${ragSection.group(1)!.trim()}';
      }
    }

    // Simple offline math evaluator
    final mathMatch =
        RegExp(r'(-?\d+(?:\.\d+)?)\s*([+\-*/])\s*(-?\d+(?:\.\d+)?)')
            .firstMatch(lower);
    if (mathMatch != null) {
      final a = double.tryParse(mathMatch.group(1)!);
      final op = mathMatch.group(2)!;
      final b = double.tryParse(mathMatch.group(3)!);
      if (a != null && b != null) {
        final res = switch (op) {
          '+' => a + b,
          '-' => a - b,
          '*' => a * b,
          '/' => b != 0 ? a / b : double.nan,
          _ => double.nan,
        };
        if (!res.isNaN) {
          final formatted = res == res.roundToDouble()
              ? res.toInt().toString()
              : res.toStringAsFixed(2);
          return 'The result is $formatted, sir.';
        }
      }
    }

    if (lower.contains('hello') ||
        lower.contains('hi jarvis') ||
        lower == 'hi' ||
        lower == 'hey') {
      return 'At your service, sir. All systems are online and awaiting your command.';
    }

    if (lower.contains('time') || lower.contains('date')) {
      final now = DateTime.now();
      return 'It is ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} on ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}, sir.';
    }

    return 'I\'m currently running on my offline core, sir. Tap the Brain icon (🧠) in the top bar to connect Groq, OpenAI, or local Ollama for full AI reasoning.';
  }
}

/// Orchestrates prompt construction with memory, RAG context, and the active LLM backend.
class JarvisLlmService {
  OnDeviceLlmBackend backend;

  JarvisLlmService({OnDeviceLlmBackend? backend})
      : backend = backend ?? LocalRuleLlmBackend();

  void configureApiBrain({
    required String endpointUrl,
    required String apiKey,
    required String model,
  }) {
    if (endpointUrl.trim().isEmpty) {
      backend = LocalRuleLlmBackend();
    } else {
      backend = OpenAiCompatibleBackend(
        endpointUrl: endpointUrl.trim(),
        apiKey: apiKey.trim(),
        model: model.trim().isEmpty ? 'llama-3.1-8b-instant' : model.trim(),
      );
    }
  }

  /// Downloads a free, open-weight GGUF model from Hugging Face to local storage.
  Future<String> downloadFreeModel({
    required void Function(double progress) onProgress,
  }) async {
    // Free Apache 2.0 Qwen2.5-0.5B-Instruct Q4_K_M (~400 MB) - no login required
    const url =
        'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_k_m.gguf';
    final dir = await getApplicationDocumentsDirectory();
    final filePath = p.join(dir.path, 'jarvis_local_model.gguf');
    final file = File(filePath);

    final request = http.Request('GET', Uri.parse(url));
    final response = await request.send();
    final total = response.contentLength ?? 0;
    int received = 0;

    final sink = file.openWrite();
    await for (final chunk in response.stream) {
      sink.add(chunk);
      received += chunk.length;
      if (total > 0) {
        onProgress(received / total);
      }
    }
    await sink.close();
    await backend.loadModel(filePath);
    return filePath;
  }

  Future<String> respond({
    required String userInput,
    required List<MemoryItem> memories,
    required List<KnowledgeChunk> knowledge,
  }) async {
    final buffer = StringBuffer();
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
    try {
      return await backend.generate(buffer.toString());
    } catch (e) {
      return 'Brain connection error: $e';
    }
  }
}
