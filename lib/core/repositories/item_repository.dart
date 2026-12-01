import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../ids/ids.dart';
import '../models/item.dart';
import '../search/search_text.dart';
import '../text/tags.dart';
import '../time/hlc.dart';

class ItemRepository {
  ItemRepository(this.db, this.clock);

  final AppDatabase db;
  final HlcClock clock;

  Future<List<Item>> all(String chatId) async {
    final rows = await (db.select(db.items)
          ..where((t) => t.chatId.equals(chatId) & t.deleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
    return Future.wait(rows.map(_toItem));
  }

  Future<Item> add({
    required String chatId,
    String? text,
    Uri? url,
    List<String> tags = const [],
  }) async {
    final id = Ids().newId();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final hlc = clock.next().text;
    final trimmed = text?.trim();
    final itemText = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    final normalizedTags = tags
        .map(normalizeTag)
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
    if (itemText == null && url == null && normalizedTags.isEmpty) {
      throw ArgumentError('An item needs text, a URL or a tag');
    }
    final searchText = buildSearchText(
      text: itemText,
      url: url?.toString(),
      domain: url?.host,
      tags: normalizedTags,
    );
    await db.transaction(() async {
      await db.into(db.items).insert(
            ItemsCompanion.insert(
              id: id,
              chatId: chatId,
              itemText: Value(itemText),
              url: Value(url?.toString()),
              domain: Value(url?.host),
              searchText: Value(searchText),
              hlc: hlc,
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          );
      for (final tag in normalizedTags) {
        await db.into(db.itemTags).insert(
              ItemTagsCompanion.insert(
                itemId: id,
                tagNormalized: tag,
                tagName: tag,
                hlc: hlc,
              ),
            );
      }
      await db.customStatement(
        'INSERT INTO items_fts(item_id, search_text) VALUES (?, ?)',
        [id, searchText],
      );
      await db.into(db.syncDirty).insert(
            SyncDirtyCompanion.insert(entityType: 'item', entityId: id),
          );
    });
    return Item(
      id: id,
      chatId: chatId,
      createdAt: DateTime.fromMillisecondsSinceEpoch(nowMs),
      text: itemText,
      url: url?.toString(),
      domain: url?.host,
      tags: normalizedTags,
    );
  }

  Future<void> delete(String itemId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      await (db.update(db.items)..where((t) => t.id.equals(itemId))).write(
        ItemsCompanion(deleted: const Value(true), updatedAt: Value(now)),
      );
      await db.customStatement('DELETE FROM items_fts WHERE item_id = ?', [itemId]);
      await db.into(db.syncDirty).insertOnConflictUpdate(
            SyncDirtyCompanion.insert(entityType: 'item', entityId: itemId),
          );
    });
  }

  Future<List<Item>> search(String chatId, String query) async {
    final terms = query.trim().split(RegExp(r'\s+')).where((t) =>
        RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(t));
    if (terms.isEmpty) return const [];
    final match = terms
        .map((t) => '"${t.replaceAll('"', '""')}"*')
        .join(' AND ');
    final rows = await db.customSelect(
      'SELECT item_id FROM items_fts WHERE items_fts MATCH ?',
      variables: [Variable.withString(match)],
    ).get();
    final ids = rows.map((r) => r.read<String>('item_id')).toList();
    if (ids.isEmpty) return const [];
    final items = await (db.select(db.items)
          ..where((t) =>
              t.id.isIn(ids) &
              t.chatId.equals(chatId) &
              t.deleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
    return Future.wait(items.map(_toItem));
  }

  Future<Item> _toItem(ItemRow row) async {
    final tagRows = await (db.select(db.itemTags)
          ..where((t) => t.itemId.equals(row.id) & t.present.equals(true)))
        .get();
    final attachmentRows = await (db.select(db.attachments)
          ..where((t) => t.itemId.equals(row.id) & t.deleted.equals(false)))
        .get();
    return Item(
      id: row.id,
      chatId: row.chatId,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt),
      text: row.itemText,
      url: row.url,
      title: row.title,
      description: row.description,
      domain: row.domain,
      tags: tagRows.map((t) => t.tagName).toList(),
      attachments: attachmentRows.map(_toAttachment).toList(),
    );
  }

  Attachment _toAttachment(AttachmentRow row) => Attachment(
        id: row.id,
        fileName: row.fileName,
        kind: switch (row.kind) {
          'image' => AttachmentKind.image,
          'video' => AttachmentKind.video,
          'audio' => AttachmentKind.audio,
          _ => AttachmentKind.file,
        },
        sizeBytes: row.sizeBytes,
      );
}
