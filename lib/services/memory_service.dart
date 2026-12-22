import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/jarvis_models.dart';

/// Persistent on-device memory, conversation history, and learning engine.
class MemoryService {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'jarvis_memory.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE memories (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            mem_key TEXT NOT NULL UNIQUE,
            mem_value TEXT NOT NULL,
            category TEXT NOT NULL,
            confidence REAL NOT NULL DEFAULT 1.0,
            last_accessed TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            role TEXT NOT NULL,
            content TEXT NOT NULL,
            timestamp TEXT NOT NULL,
            action_tag TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE knowledge_chunks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            source_name TEXT NOT NULL,
            content TEXT NOT NULL,
            keywords TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  /// Stores or reinforces a memory item.
  Future<void> remember({
    required String key,
    required String value,
    String category = 'general',
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      'memories',
      where: 'mem_key = ?',
      whereArgs: [key.toLowerCase().trim()],
    );

    if (existing.isNotEmpty) {
      final currentConfidence =
          (existing.first['confidence'] as num?)?.toDouble() ?? 1.0;
      await db.update(
        'memories',
        {
          'mem_value': value.trim(),
          'category': category,
          'confidence': (currentConfidence + 0.2).clamp(0.0, 5.0),
          'last_accessed': now,
        },
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    } else {
      await db.insert('memories', {
        'mem_key': key.toLowerCase().trim(),
        'mem_value': value.trim(),
        'category': category,
        'confidence': 1.0,
        'last_accessed': now,
        'created_at': now,
      });
    }
  }

  /// Automatically extracts and learns facts/preferences from user input.
  Future<List<MemoryItem>> learnFromInteraction(String userInput) async {
    final learned = <MemoryItem>[];
    final lower = userInput.toLowerCase().trim();
    final now = DateTime.now();

    // Pattern 1: "my name is X" / "call me X"
    final nameMatch = RegExp(
      r'(?:my name is|call me)\s+([a-zA-Z0-9_\- ]{2,30})',
      caseSensitive: false,
    ).firstMatch(userInput);
    if (nameMatch != null) {
      final name = nameMatch.group(1)!.trim();
      await remember(key: 'user_name', value: name, category: 'identity');
      learned.add(MemoryItem(
        key: 'user_name',
        value: name,
        category: 'identity',
        lastAccessed: now,
        createdAt: now,
      ));
    }

    // Pattern 2: "remember that X" / "don't forget X"
    final rememberMatch = RegExp(
      r'(?:remember that|don’t forget|dont forget|note that)\s+(.+)',
      caseSensitive: false,
    ).firstMatch(userInput);
    if (rememberMatch != null) {
      final fact = rememberMatch.group(1)!.trim();
      final key = 'fact_${fact.hashCode.abs()}';
      await remember(key: key, value: fact, category: 'user_fact');
      learned.add(MemoryItem(
        key: key,
        value: fact,
        category: 'user_fact',
        lastAccessed: now,
        createdAt: now,
      ));
    }

    // Pattern 3: "i like X" / "i prefer X" / "my favorite X is Y"
    final prefMatch = RegExp(
      r'(?:i like|i prefer|i love|my favorite .*? is)\s+(.+)',
      caseSensitive: false,
    ).firstMatch(lower);
    if (prefMatch != null) {
      final pref = prefMatch.group(0)!.trim();
      final key = 'pref_${pref.hashCode.abs()}';
      await remember(key: key, value: pref, category: 'preference');
      learned.add(MemoryItem(
        key: key,
        value: pref,
        category: 'preference',
        lastAccessed: now,
        createdAt: now,
      ));
    }

    return learned;
  }

  /// Recalls memories relevant to the query, reinforcing their access timestamp.
  Future<List<MemoryItem>> recallRelevant(String query, {int limit = 5}) async {
    final db = await database;
    final rows = await db.query(
      'memories',
      orderBy: 'confidence DESC, last_accessed DESC',
    );

    final terms = query
        .toLowerCase()
        .split(RegExp(r'\W+'))
        .where((t) => t.length > 2)
        .toSet();

    final all = rows.map(MemoryItem.fromMap).toList();
    if (terms.isEmpty) return all.take(limit).toList();

    final scored = <MapEntry<MemoryItem, double>>[];
    for (final item in all) {
      final haystack = '${item.key} ${item.value} ${item.category}'.toLowerCase();
      double score = item.confidence * 0.5;
      for (final term in terms) {
        if (haystack.contains(term)) score += 2.0;
      }
      if (item.category == 'identity') score += 1.5;
      scored.add(MapEntry(item, score));
    }

    scored.sort((a, b) => b.value.compareTo(a.value));
    return scored.take(limit).map((e) => e.key).toList();
  }

  Future<List<MemoryItem>> getAllMemories() async {
    final db = await database;
    final rows = await db.query(
      'memories',
      orderBy: 'confidence DESC, last_accessed DESC',
    );
    return rows.map(MemoryItem.fromMap).toList();
  }

  Future<void> deleteMemory(int id) async {
    final db = await database;
    await db.delete('memories', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> saveMessage(ChatMessage message) async {
    final db = await database;
    await db.insert('messages', message.toMap());
  }

  Future<List<ChatMessage>> getRecentMessages({int limit = 50}) async {
    final db = await database;
    final rows = await db.query(
      'messages',
      orderBy: 'id DESC',
      limit: limit,
    );
    return rows.reversed.map(ChatMessage.fromMap).toList();
  }

  Future<void> clearMessages() async {
    final db = await database;
    await db.delete('messages');
  }

  Future<void> insertKnowledgeChunk(KnowledgeChunk chunk) async {
    final db = await database;
    await db.insert('knowledge_chunks', chunk.toMap());
  }

  Future<List<KnowledgeChunk>> getAllKnowledgeChunks() async {
    final db = await database;
    final rows = await db.query('knowledge_chunks', orderBy: 'id DESC');
    return rows.map(KnowledgeChunk.fromMap).toList();
  }

  Future<void> clearKnowledgeSource(String sourceName) async {
    final db = await database;
    await db.delete(
      'knowledge_chunks',
      where: 'source_name = ?',
      whereArgs: [sourceName],
    );
  }
}
