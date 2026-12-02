import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../ids/ids.dart';
import '../models/chat.dart';
import '../time/hlc.dart';

String _maxHlc(String a, String b) => a.compareTo(b) >= 0 ? a : b;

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
    await db.transaction(() async {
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
      await db
          .into(db.syncDirty)
          .insertOnConflictUpdate(
            SyncDirtyCompanion.insert(entityType: 'chat', entityId: id),
          );
    });
    return Chat(id: id, name: trimmed);
  }

  Future<void> rename(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final hlc = clock.next().text;
    await db.transaction(() async {
      final changed =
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
      if (changed == 0) return;
      await db
          .into(db.syncDirty)
          .insertOnConflictUpdate(
            SyncDirtyCompanion.insert(entityType: 'chat', entityId: id),
          );
    });
  }

  Future<void> delete(String id) async {
    final chat = await (db.select(db.chats)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (chat == null || chat.isSaved) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final hlc = clock.next().text;
    await db.transaction(() async {
      final itemRows = await (db.select(
        db.items,
      )..where((t) => t.chatId.equals(id))).get();
      final itemIds = [for (final item in itemRows) item.id];
      final attachmentRows = itemIds.isEmpty
          ? <AttachmentRow>[]
          : await (db.select(
              db.attachments,
            )..where((t) => t.itemId.isIn(itemIds))).get();
      await (db.update(db.chats)..where((t) => t.id.equals(id))).write(
        ChatsCompanion(
          deleted: const Value(true),
          hlc: Value(_maxHlc(chat.hlc, hlc)),
          updatedAt: Value(chat.updatedAt > now ? chat.updatedAt : now),
        ),
      );
      for (final item in itemRows) {
        await (db.update(db.items)..where((t) => t.id.equals(item.id))).write(
          ItemsCompanion(
            deleted: const Value(true),
            hlc: Value(_maxHlc(item.hlc, hlc)),
            updatedAt: Value(item.updatedAt > now ? item.updatedAt : now),
          ),
        );
      }
      for (final attachment in attachmentRows) {
        await (db.update(
          db.attachments,
        )..where((t) => t.id.equals(attachment.id))).write(
          AttachmentsCompanion(
            deleted: const Value(true),
            hlc: Value(_maxHlc(attachment.hlc, hlc)),
          ),
        );
      }
      for (final itemId in itemIds) {
        await db.customStatement('DELETE FROM items_fts WHERE item_id = ?', [itemId]);
      }
      await db
          .into(db.syncDirty)
          .insertOnConflictUpdate(
            SyncDirtyCompanion.insert(entityType: 'chat', entityId: id),
          );
      for (final itemId in itemIds) {
        await db
            .into(db.syncDirty)
            .insertOnConflictUpdate(
              SyncDirtyCompanion.insert(entityType: 'item', entityId: itemId),
            );
      }
      for (final attachment in attachmentRows) {
        await db
            .into(db.syncDirty)
            .insertOnConflictUpdate(
              SyncDirtyCompanion.insert(
                entityType: 'attachment',
                entityId: attachment.id,
              ),
            );
      }
    });
  }
}
