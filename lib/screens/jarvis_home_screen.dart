import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/jarvis_models.dart';
import '../services/device_action_service.dart';
import '../services/llm_service.dart';
import '../services/memory_service.dart';
import '../services/rag_service.dart';
import '../services/voice_service.dart';
import '../widgets/jarvis_orb.dart';

class JarvisHomeScreen extends StatefulWidget {
  final MemoryService memoryService;
  final RagService ragService;
  final JarvisLlmService llmService;
  final VoiceService voiceService;
  final DeviceActionService actionService;

  const JarvisHomeScreen({
    super.key,
    required this.memoryService,
    required this.ragService,
    required this.llmService,
    required this.voiceService,
    required this.actionService,
  });

  @override
  State<JarvisHomeScreen> createState() => _JarvisHomeScreenState();
}

class _JarvisHomeScreenState extends State<JarvisHomeScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  JarvisState _state = JarvisState.idle;
  List<ChatMessage> _messages = [];
  bool _ttsEnabled = true;
  bool _wakeWordEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final history = await widget.memoryService.getRecentMessages();
      if (!mounted) return;
      setState(() {
        _messages = history;
      });
      _scrollToBottom();
    } catch (_) {
      // Ignore DB errors in widget-only test environments
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleSend([String? overrideText]) async {
    final text = (overrideText ?? _inputController.text).trim();
    if (text.isEmpty) return;

    _inputController.clear();
    final userMsg = ChatMessage(
      role: MessageRole.user,
      content: text,
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages = [..._messages, userMsg];
      _state = JarvisState.thinking;
    });
    _scrollToBottom();

    try {
      await widget.memoryService.saveMessage(userMsg);
    } catch (_) {}

    // 1. Learn from user interaction
    List<MemoryItem> learned = [];
    try {
      learned = await widget.memoryService.learnFromInteraction(text);
    } catch (_) {}

    // 2. Check if it's a direct device action
    final actionResult = await widget.actionService.tryExecute(text);
    String replyText;
    String? actionTag = actionResult.actionTag;

    if (actionResult.handled && actionResult.response != null) {
      setState(() => _state = JarvisState.executing);
      replyText = actionResult.response!;
    } else {
      // 3. Recall relevant memories & local RAG knowledge
      List<MemoryItem> memories = [];
      List<KnowledgeChunk> knowledge = [];
      try {
        memories = await widget.memoryService.recallRelevant(text);
        knowledge = await widget.ragService.search(text);
      } catch (_) {}

      if (knowledge.isNotEmpty) {
        actionTag ??= 'RAG: ${knowledge.first.sourceName}';
      } else if (learned.isNotEmpty) {
        actionTag ??= 'LEARNED: ${learned.first.key}';
      }

      replyText = await widget.llmService.respond(
        userInput: text,
        memories: memories,
        knowledge: knowledge,
      );

      final llmAction = await widget.actionService.executeLlmActionTag(replyText);
      if (llmAction.handled) {
        actionTag = llmAction.actionTag;
        replyText = replyText
            .replaceAll(RegExp(r'\[\[ACTION:[^\]]+\]\]'), '')
            .trim();
        if (replyText.isEmpty && llmAction.response != null) {
          replyText = llmAction.response!;
        }
      }
    }

    final jarvisMsg = ChatMessage(
      role: MessageRole.jarvis,
      content: replyText,
      timestamp: DateTime.now(),
      actionTag: actionTag,
    );

    try {
      await widget.memoryService.saveMessage(jarvisMsg);
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _messages = [..._messages, jarvisMsg];
      _state = _ttsEnabled ? JarvisState.speaking : JarvisState.idle;
    });
    _scrollToBottom();

    if (_ttsEnabled) {
      await widget.voiceService.speak(replyText);
      if (mounted) {
        setState(() => _state = JarvisState.idle);
      }
    }
  }

  Future<void> _toggleVoice() async {
    if (_state == JarvisState.listening) {
      await widget.voiceService.stopListening();
      setState(() => _state = JarvisState.idle);
      return;
    }

    setState(() => _state = JarvisState.listening);
    await widget.voiceService.startListening(
      onResult: (text, isFinal) {
        _inputController.text = text;
        if (isFinal && text.trim().isNotEmpty) {
          widget.voiceService.stopListening();
          _handleSend(text);
        }
      },
    );
  }

  Future<void> _toggleWakeWord() async {
    if (_wakeWordEnabled) {
      await widget.voiceService.stopWakeWordListening();
      setState(() => _wakeWordEnabled = false);
      return;
    }

    final started = await widget.voiceService.startWakeWordListening(
      onWakeDetected: (command) async {
        if (!mounted) return;
        if (command.isNotEmpty) {
          await _handleSend(command);
        } else {
          if (_ttsEnabled) {
            await widget.voiceService.speak('Yes?');
          }
          await _toggleVoice();
        }
      },
    );
    if (!mounted) return;
    if (started) {
      setState(() => _wakeWordEnabled = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Microphone permission required for "Hey Jarvis" wake word.'),
        ),
      );
    }
  }

  Future<void> _openMemorySheet() async {
    final memories = await widget.memoryService.getAllMemories();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0D1321),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ON-DEVICE MEMORY BANK',
                    style: TextStyle(
                      color: Color(0xFF00E5FF),
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: memories.isEmpty
                        ? const Center(
                            child: Text(
                              'No memories stored yet.\nTell Jarvis your name, preferences, or facts to remember.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white54),
                            ),
                          )
                        : ListView.builder(
                            itemCount: memories.length,
                            itemBuilder: (_, i) {
                              final m = memories[i];
                              return ListTile(
                                title: Text(
                                  m.value,
                                  style: const TextStyle(color: Colors.white),
                                ),
                                subtitle: Text(
                                  '${m.category.toUpperCase()} • Confidence ${m.confidence.toStringAsFixed(1)}',
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent),
                                  onPressed: () async {
                                    if (m.id != null) {
                                      await widget.memoryService
                                          .deleteMemory(m.id!);
                                      memories.removeAt(i);
                                      setSheetState(() {});
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openKnowledgeDialog() async {
    final noteController = TextEditingController();
    final titleController = TextEditingController(text: 'Quick Note');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0D1321),
        title: const Text(
          'LOCAL KNOWLEDGE (RAG)',
          style: TextStyle(color: Color(0xFF00E5FF), fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Note Title',
                labelStyle: TextStyle(color: Colors.white54),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteController,
              maxLines: 4,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Paste note content to index locally',
                labelStyle: TextStyle(color: Colors.white54),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final count = await widget.ragService.pickAndIndexFile();
              if (mounted && count > 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Indexed $count chunks from file.')),
                );
              }
            },
            child: const Text('PICK FILE'),
          ),
          ElevatedButton(
            onPressed: () async {
              final text = noteController.text.trim();
              if (text.isNotEmpty) {
                final count = await widget.ragService.indexText(
                  sourceName: titleController.text.trim().isEmpty
                      ? 'Quick Note'
                      : titleController.text.trim(),
                  text: text,
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Indexed $count note chunks.')),
                  );
                }
              }
            },
            child: const Text('INDEX NOTE'),
          ),
        ],
      ),
    );
  }

  Future<void> _openBrainSettingsDialog() async {
    final endpointCtrl = TextEditingController(
      text: 'https://api.groq.com/openai/v1/chat/completions',
    );
    final keyCtrl = TextEditingController();
    final modelCtrl = TextEditingController(text: 'llama-3.1-8b-instant');

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0D1321),
        title: const Text(
          'JARVIS BRAIN CONFIG',
          style: TextStyle(color: Color(0xFF00E5FF), fontSize: 16),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Connect Groq, OpenAI, or local Ollama for full AI reasoning & tool execution.',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: endpointCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'API Endpoint URL',
                  labelStyle: TextStyle(color: Colors.white54),
                ),
              ),
              TextField(
                controller: keyCtrl,
                obscureText: true,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'API Key (blank for local Ollama)',
                  labelStyle: TextStyle(color: Colors.white54),
                ),
              ),
              TextField(
                controller: modelCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Model Name',
                  labelStyle: TextStyle(color: Colors.white54),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              widget.llmService.configureApiBrain(
                endpointUrl: '',
                apiKey: '',
                model: '',
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('USE OFFLINE'),
          ),
          ElevatedButton(
            onPressed: () {
              widget.llmService.configureApiBrain(
                endpointUrl: endpointCtrl.text,
                apiKey: keyCtrl.text,
                model: modelCtrl.text,
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('CONNECT BRAIN'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060A12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A101D),
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'J.A.R.V.I.S.',
              style: TextStyle(
                color: Color(0xFF00E5FF),
                fontWeight: FontWeight.w800,
                letterSpacing: 3.0,
                fontSize: 18,
              ),
            ),
            Text(
              widget.llmService.backend.modelName,
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Configure AI Brain',
            icon: const Icon(Icons.memory, color: Color(0xFF00E5FF)),
            onPressed: _openBrainSettingsDialog,
          ),
          IconButton(
            tooltip: _wakeWordEnabled
                ? 'Disable "Hey Jarvis" Wake Word'
                : 'Enable "Hey Jarvis" Wake Word',
            icon: Icon(
              Icons.hearing,
              color: _wakeWordEnabled
                  ? const Color(0xFF00FF9D)
                  : Colors.white54,
            ),
            onPressed: _toggleWakeWord,
          ),
          IconButton(
            tooltip: 'Local Knowledge (RAG)',
            icon: const Icon(Icons.folder_special_outlined,
                color: Color(0xFF00E5FF)),
            onPressed: _openKnowledgeDialog,
          ),
          IconButton(
            tooltip: 'Memory Bank',
            icon: const Icon(Icons.psychology_outlined,
                color: Color(0xFF00E5FF)),
            onPressed: _openMemorySheet,
          ),
          IconButton(
            tooltip: _ttsEnabled ? 'Mute Voice' : 'Unmute Voice',
            icon: Icon(
              _ttsEnabled ? Icons.volume_up : Icons.volume_off,
              color: Colors.white70,
            ),
            onPressed: () {
              setState(() => _ttsEnabled = !_ttsEnabled);
              if (!_ttsEnabled) widget.voiceService.stopSpeaking();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 12),
          JarvisOrb(state: _state, onTap: _toggleVoice),
          const SizedBox(height: 8),
          Expanded(
            child: _messages.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        'Tap the orb to speak or type a command.\nTry: "My name is Alex", "Open settings", or index a local note.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white38, height: 1.5),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) => _MessageBubble(message: _messages[i]),
                  ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      decoration: const BoxDecoration(
        color: Color(0xFF0A101D),
        border: Border(top: BorderSide(color: Color(0xFF162238))),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _toggleVoice,
            icon: Icon(
              _state == JarvisState.listening ? Icons.mic : Icons.mic_none,
              color: _state == JarvisState.listening
                  ? const Color(0xFF00FF9D)
                  : const Color(0xFF00E5FF),
            ),
          ),
          Expanded(
            child: TextField(
              controller: _inputController,
              style: const TextStyle(color: Colors.white),
              onSubmitted: (_) => _handleSend(),
              decoration: const InputDecoration(
                hintText: 'Command Jarvis...',
                hintStyle: TextStyle(color: Colors.white38),
                border: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            onPressed: () => _handleSend(),
            icon: const Icon(Icons.send_rounded, color: Color(0xFF00E5FF)),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == MessageRole.user;
    final timeStr = DateFormat('HH:mm').format(message.timestamp);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        decoration: BoxDecoration(
          color: isUser
              ? const Color(0xFF13293D)
              : const Color(0xFF0D1526),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isUser
                ? const Color(0xFF1E4976)
                : const Color(0xFF00E5FF).withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.actionTag != null) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  message.actionTag!,
                  style: const TextStyle(
                    color: Color(0xFF00E5FF),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
            Text(
              message.content,
              style: const TextStyle(color: Colors.white, height: 1.4),
            ),
            const SizedBox(height: 4),
            Text(
              timeStr,
              style: const TextStyle(color: Colors.white38, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}
