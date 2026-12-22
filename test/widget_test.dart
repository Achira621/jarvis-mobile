import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_mobile/main.dart';
import 'package:jarvis_mobile/models/jarvis_models.dart';
import 'package:jarvis_mobile/services/llm_service.dart';
import 'package:jarvis_mobile/services/voice_service.dart';

void main() {
  testWidgets('JarvisApp renders HUD title and orb', (WidgetTester tester) async {
    await tester.pumpWidget(const JarvisApp());
    expect(find.text('J.A.R.V.I.S.'), findsOneWidget);
    expect(find.text('IDLE'), findsOneWidget);
  });

  test('JarvisLlmService recalls user_name from memory', () async {
    final llm = JarvisLlmService();
    final now = DateTime.now();
    final reply = await llm.respond(
      userInput: 'Who am I?',
      memories: [
        MemoryItem(
          key: 'user_name',
          value: 'Tony',
          category: 'identity',
          lastAccessed: now,
          createdAt: now,
        ),
      ],
      knowledge: [],
    );
    expect(reply, contains('Tony'));
  });

  test('JarvisLlmService uses local RAG knowledge when provided', () async {
    final llm = JarvisLlmService();
    final reply = await llm.respond(
      userInput: 'What is the WiFi password?',
      memories: [],
      knowledge: [
        KnowledgeChunk(
          sourceName: 'home_notes.txt',
          content: 'Home WiFi password is StarkTower2026.',
          keywords: 'wifi password starktower2026',
          createdAt: DateTime.now(),
        ),
      ],
    );
    expect(reply, contains('StarkTower2026'));
  });

  test('VoiceService.extractWakeCommand detects Hey Jarvis and extracts command', () {
    expect(VoiceService.extractWakeCommand('hello world'), isNull);
    expect(VoiceService.extractWakeCommand('Hey Jarvis'), '');
    expect(
      VoiceService.extractWakeCommand('Hey Jarvis, what is the time?'),
      'what is the time?',
    );
    expect(
      VoiceService.extractWakeCommand('OK Jarvis open settings'),
      'open settings',
    );
  });
}
