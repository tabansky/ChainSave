import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../ids/ids.dart';
import '../models/chat.dart';
import '../time/hlc.dart';

class ChatRepository {
  ChatRepository(this.db, this.clock);

  final AppDatabase db;
  final HlcClock clock;

  Future<List<Chat>> all() async {
    final rows = await (db.select(db.chats)
          ..where((t) => t.deleted.equals(false)))
        .get();
    rows.sort((a, b) {
      if (a.isSaved != b.isSaved) return a.isSaved ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return rows
        .map((r) => Chat(id: r.id, name: r.name, isSaved: r.isSaved))
        .toList();
  }

  Future<Chat> create(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name');
    final id = Ids().newId();
    final now = DateTime.now().millisecondsSinceEpoch;
    final hlc = clock.next().text;
    await db.into(db.chats).insert(
          ChatsCompanion.insert(
            id: id,
            name: trimmed,
            nameNormalized: trimmed.toLowerCase(),
            hlc: hlc,
            fieldHlc: Value(jsonEncode({'name': hlc})),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return Chat(id: id, name: trimmed);
  }

  Future<void> rename(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final hlc = clock.next().text;
    await (db.update(db.chats)
          ..where((t) => t.id.equals(id) & t.isSaved.equals(false)))
        .write(
      ChatsCompanion(
        name: Value(trimmed),
        nameNormalized: Value(trimmed.toLowerCase()),
        hlc: Value(hlc),
        fieldHlc: Value(jsonEncode({'name': hlc})),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> delete(String id) async {
    final chat = await (db.select(db.chats)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (chat == null || chat.isSaved) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      final itemIds = await (db.selectOnly(db.items)
            ..addColumns([db.items.id])
            ..where(db.items.chatId.equals(id)))
          .map((r) => r.read(db.items.id)!)
          .get();
      await (db.update(db.chats)..where((t) => t.id.equals(id)))
          .write(ChatsCompanion(deleted: const Value(true), updatedAt: Value(now)));
      await (db.update(db.items)..where((t) => t.chatId.equals(id)))
          .write(ItemsCompanion(deleted: const Value(true), updatedAt: Value(now)));
      if (itemIds.isNotEmpty) {
        await (db.update(db.attachments)
              ..where((t) => t.itemId.isIn(itemIds)))
            .write(const AttachmentsCompanion(deleted: Value(true)));
      }
      for (final itemId in itemIds) {
        await db.customStatement('DELETE FROM items_fts WHERE item_id = ?', [itemId]);
      }
    });
  }
}
