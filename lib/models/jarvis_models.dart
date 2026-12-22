enum JarvisState {
  idle,
  listening,
  thinking,
  speaking,
  executing,
}

enum MessageRole {
  user,
  jarvis,
  system,
}

class ChatMessage {
  final int? id;
  final MessageRole role;
  final String content;
  final DateTime timestamp;
  final String? actionTag;

  const ChatMessage({
    this.id,
    required this.role,
    required this.content,
    required this.timestamp,
    this.actionTag,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'role': role.name,
        'content': content,
        'timestamp': timestamp.toIso8601String(),
        'action_tag': actionTag,
      };

  factory ChatMessage.fromMap(Map<String, dynamic> map) => ChatMessage(
        id: map['id'] as int?,
        role: MessageRole.values.firstWhere(
          (e) => e.name == map['role'],
          orElse: () => MessageRole.jarvis,
        ),
        content: map['content'] as String,
        timestamp: DateTime.parse(map['timestamp'] as String),
        actionTag: map['action_tag'] as String?,
      );
}

class MemoryItem {
  final int? id;
  final String key;
  final String value;
  final String category;
  final double confidence;
  final DateTime lastAccessed;
  final DateTime createdAt;

  const MemoryItem({
    this.id,
    required this.key,
    required this.value,
    this.category = 'general',
    this.confidence = 1.0,
    required this.lastAccessed,
    required this.createdAt,
  });

  MemoryItem copyWith({
    int? id,
    String? key,
    String? value,
    String? category,
    double? confidence,
    DateTime? lastAccessed,
    DateTime? createdAt,
  }) {
    return MemoryItem(
      id: id ?? this.id,
      key: key ?? this.key,
      value: value ?? this.value,
      category: category ?? this.category,
      confidence: confidence ?? this.confidence,
      lastAccessed: lastAccessed ?? this.lastAccessed,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'mem_key': key,
        'mem_value': value,
        'category': category,
        'confidence': confidence,
        'last_accessed': lastAccessed.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
      };

  factory MemoryItem.fromMap(Map<String, dynamic> map) => MemoryItem(
        id: map['id'] as int?,
        key: map['mem_key'] as String,
        value: map['mem_value'] as String,
        category: (map['category'] as String?) ?? 'general',
        confidence: (map['confidence'] as num?)?.toDouble() ?? 1.0,
        lastAccessed: DateTime.parse(map['last_accessed'] as String),
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}

class KnowledgeChunk {
  final int? id;
  final String sourceName;
  final String content;
  final String keywords;
  final DateTime createdAt;

  const KnowledgeChunk({
    this.id,
    required this.sourceName,
    required this.content,
    required this.keywords,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'source_name': sourceName,
        'content': content,
        'keywords': keywords,
        'created_at': createdAt.toIso8601String(),
      };

  factory KnowledgeChunk.fromMap(Map<String, dynamic> map) => KnowledgeChunk(
        id: map['id'] as int?,
        sourceName: map['source_name'] as String,
        content: map['content'] as String,
        keywords: map['keywords'] as String,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
