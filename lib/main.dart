import 'package:flutter/material.dart';
import 'screens/jarvis_home_screen.dart';
import 'services/device_action_service.dart';
import 'services/llm_service.dart';
import 'services/memory_service.dart';
import 'services/rag_service.dart';
import 'services/voice_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JarvisApp());
}

class JarvisApp extends StatelessWidget {
  const JarvisApp({super.key});

  @override
  Widget build(BuildContext context) {
    final memoryService = MemoryService();
    final ragService = RagService(memoryService);
    final llmService = JarvisLlmService();
    final voiceService = VoiceService();
    final actionService = DeviceActionService();

    return MaterialApp(
      title: 'J.A.R.V.I.S.',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF060A12),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00E5FF),
          secondary: Color(0xFF00FF9D),
        ),
      ),
      home: JarvisHomeScreen(
        memoryService: memoryService,
        ragService: ragService,
        llmService: llmService,
        voiceService: voiceService,
        actionService: actionService,
      ),
    );
  }
}
