import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../ids/ids.dart';
import '../models/item.dart';
import '../search/search_text.dart';
import '../storage/stored_blob.dart';
import '../text/tags.dart';
import '../time/hlc.dart';

String _maxHlc(String a, String b) => a.compareTo(b) >= 0 ? a : b;

class ItemRepository {
  ItemRepository(this.db, this.clock);

  final AppDatabase db;
  final HlcClock clock;

  Future<List<Item>> all(String chatId) async {
    final rows =
        await (db.select(db.items)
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
    List<StoredBlob> attachments = const [],
  }) async {
    final ids = Ids();
    final id = ids.newId();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final hlc = clock.next().text;
    final trimmed = text?.trim();
    final itemText = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    final normalizedTags = tags
        .map(normalizeTag)
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
    if (itemText == null &&
        url == null &&
        normalizedTags.isEmpty &&
        attachments.isEmpty) {
      throw ArgumentError('An item needs text, a URL, a tag or an attachment');
    }
    final searchText = buildSearchText(
      text: itemText,
      url: url?.toString(),
      domain: url?.host,
      tags: normalizedTags,
      fileNames: [for (final blob in attachments) blob.fileName],
    );
    final fieldHlc = jsonEncode({
      if (itemText != null) 'text': hlc,
      if (url != null) 'url': hlc,
      if (url != null) 'domain': hlc,
    });
    final stored = [
      for (final blob in attachments)
        Attachment(
          id: ids.newId(),
          blobId: blob.id,
          fileName: blob.fileName,
          kind: attachmentKindForName(blob.fileName),
          sizeBytes: blob.sizeBytes,
        ),
    ];
    await db.transaction(() async {
      await db
          .into(db.items)
          .insert(
            ItemsCompanion.insert(
              id: id,
              chatId: chatId,
              itemText: Value(itemText),
              url: Value(url?.toString()),
              domain: Value(url?.host),
              searchText: Value(searchText),
              hlc: hlc,
              fieldHlc: Value(fieldHlc),
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          );
      for (final tag in normalizedTags) {
        await db
            .into(db.itemTags)
            .insert(
              ItemTagsCompanion.insert(
                itemId: id,
                tagNormalized: tag,
                tagName: tag,
                hlc: hlc,
              ),
            );
      }
      for (var i = 0; i < attachments.length; i++) {
        final blob = attachments[i];
        final attachment = stored[i];
        await db
            .into(db.blobs)
            .insert(
              BlobsCompanion.insert(
                id: blob.id,
                path: blob.path,
                sizeBytes: blob.sizeBytes,
                sha256: blob.sha256,
                key: blob.key,
                pinned: const Value(true),
                originDeviceId: Value(clock.deviceId),
                lastAccess: Value(nowMs),
                createdAt: nowMs,
              ),
            );
        await db
            .into(db.blobMeta)
            .insert(
              BlobMetaCompanion.insert(
                id: blob.id,
                sha256: blob.sha256,
                sizeBytes: blob.sizeBytes,
                key: blob.key,
                originDeviceId: Value(clock.deviceId),
              ),
            );
        await db
            .into(db.attachments)
            .insert(
              AttachmentsCompanion.insert(
                id: attachment.id,
                itemId: id,
                kind: attachment.kind.name,
                fileName: blob.fileName,
                sizeBytes: blob.sizeBytes,
                blobId: blob.id,
                hlc: hlc,
                createdAt: nowMs,
              ),
            );
      }
      await db.customStatement(
        'INSERT INTO items_fts(item_id, search_text) VALUES (?, ?)',
        [id, searchText],
      );
      await db
          .into(db.syncDirty)
          .insertOnConflictUpdate(
            SyncDirtyCompanion.insert(entityType: 'item', entityId: id),
          );
      for (final attachment in stored) {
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
    return Item(
      id: id,
      chatId: chatId,
      createdAt: DateTime.fromMillisecondsSinceEpoch(nowMs),
      text: itemText,
      url: url?.toString(),
      domain: url?.host,
      tags: normalizedTags,
      attachments: stored,
    );
  }

  Future<void> delete(String itemId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final hlc = clock.next().text;
    await db.transaction(() async {
      final item = await (db.select(
        db.items,
      )..where((t) => t.id.equals(itemId))).getSingleOrNull();
      if (item == null) return;
      final changed =
          await (db.update(db.items)..where((t) => t.id.equals(itemId))).write(
            ItemsCompanion(
              deleted: const Value(true),
              hlc: Value(_maxHlc(item.hlc, hlc)),
              updatedAt: Value(item.updatedAt > now ? item.updatedAt : now),
            ),
          );
      if (changed == 0) return;
      final attachments = await (db.select(
        db.attachments,
      )..where((t) => t.itemId.equals(itemId))).get();
      for (final attachment in attachments) {
        await (db.update(
          db.attachments,
        )..where((t) => t.id.equals(attachment.id))).write(
          AttachmentsCompanion(
            deleted: const Value(true),
            hlc: Value(_maxHlc(attachment.hlc, hlc)),
          ),
        );
      }
      await db.customStatement('DELETE FROM items_fts WHERE item_id = ?', [
        itemId,
      ]);
      await db
          .into(db.syncDirty)
          .insertOnConflictUpdate(
            SyncDirtyCompanion.insert(entityType: 'item', entityId: itemId),
          );
      for (final attachment in attachments) {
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

  Future<bool> isLive(String itemId) async =>
      (await (db.select(db.items)
            ..where((t) => t.id.equals(itemId) & t.deleted.equals(false)))
          .getSingleOrNull()) !=
      null;

  Future<Set<String>> referencedBlobIds() async {
    final rows =
        await (db.selectOnly(db.attachments)
              ..addColumns([db.attachments.blobId])
              ..where(db.attachments.deleted.equals(false)))
            .get();
    return rows.map((r) => r.read(db.attachments.blobId)!).toSet();
  }

  /// Reads references and blob rows in one transaction so GC cannot observe a
  /// blob row that a concurrent commit already references.
  Future<({Set<String> referenced, List<BlobRow> blobs})> gcSnapshot() =>
      db.transaction(() async {
        final referenced = await referencedBlobIds();
        final blobs = await allBlobs();
        return (referenced: referenced, blobs: blobs);
      });

  Future<List<BlobRow>> allBlobs() => db.select(db.blobs).get();

  Future<BlobRow?> blobById(String id) =>
      (db.select(db.blobs)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<void> deleteBlobRow(String id) =>
      (db.delete(db.blobs)..where((t) => t.id.equals(id))).go();

  Future<List<Item>> search(String chatId, String query) async {
    final terms = query
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(t));
    if (terms.isEmpty) return const [];
    final match = terms
        .map((t) => '"${t.replaceAll('"', '""')}"*')
        .join(' AND ');
    final rows = await db
        .customSelect(
          'SELECT item_id FROM items_fts WHERE items_fts MATCH ?',
          variables: [Variable.withString(match)],
        )
        .get();
    final ids = rows.map((r) => r.read<String>('item_id')).toList();
    if (ids.isEmpty) return const [];
    final items =
        await (db.select(db.items)
              ..where(
                (t) =>
                    t.id.isIn(ids) &
                    t.chatId.equals(chatId) &
                    t.deleted.equals(false),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
            .get();
    return Future.wait(items.map(_toItem));
  }

  /// Applies fetched Open Graph metadata through the same LWW clock as every
  /// other field. Returns whether anything actually changed.
  Future<bool> applyLinkPreview(
    String itemId, {
    String? title,
    String? description,
  }) async {
    return db.transaction(() async {
      final row = await (db.select(
        db.items,
      )..where((t) => t.id.equals(itemId))).getSingleOrNull();
      if (row == null || row.deleted) return false;
      final newTitle = title ?? row.title;
      final newDescription = description ?? row.description;
      final titleChanged = newTitle != row.title;
      final descriptionChanged = newDescription != row.description;
      if (!titleChanged && !descriptionChanged) return false;
      final hlc = _maxHlc(row.hlc, clock.next().text);
      final fieldHlc = jsonDecode(row.fieldHlc) as Map<String, dynamic>;
      if (titleChanged) fieldHlc['title'] = hlc;
      if (descriptionChanged) fieldHlc['description'] = hlc;
      final tagRows = await (db.select(
        db.itemTags,
      )..where((t) => t.itemId.equals(itemId) & t.present.equals(true))).get();
      final attachmentRows = await (db.select(
        db.attachments,
      )..where((t) => t.itemId.equals(itemId) & t.deleted.equals(false))).get();
      final searchText = buildSearchText(
        text: row.itemText,
        url: row.url,
        title: newTitle,
        description: newDescription,
        domain: row.domain,
        tags: [for (final tag in tagRows) tag.tagName],
        fileNames: [
          for (final attachment in attachmentRows) attachment.fileName,
        ],
      );
      final now = DateTime.now().millisecondsSinceEpoch;
      await (db.update(db.items)..where((t) => t.id.equals(itemId))).write(
        ItemsCompanion(
          title: titleChanged ? Value(newTitle) : const Value.absent(),
          description: descriptionChanged
              ? Value(newDescription)
              : const Value.absent(),
          hlc: Value(hlc),
          fieldHlc: Value(jsonEncode(fieldHlc)),
          searchText: Value(searchText),
          updatedAt: Value(row.updatedAt > now ? row.updatedAt : now),
        ),
      );
      await db.customStatement('DELETE FROM items_fts WHERE item_id = ?', [
        itemId,
      ]);
      await db.customStatement(
        'INSERT INTO items_fts(item_id, search_text) VALUES (?, ?)',
        [itemId, searchText],
      );
      await db
          .into(db.syncDirty)
          .insertOnConflictUpdate(
            SyncDirtyCompanion.insert(entityType: 'item', entityId: itemId),
          );
      return true;
    });
  }

  Future<Item> _toItem(ItemRow row) async {
    final tagRows = await (db.select(
      db.itemTags,
    )..where((t) => t.itemId.equals(row.id) & t.present.equals(true))).get();
    final attachmentRows = await (db.select(
      db.attachments,
    )..where((t) => t.itemId.equals(row.id) & t.deleted.equals(false))).get();
    final preview = await (db.select(
      db.linkPreviews,
    )..where((t) => t.itemId.equals(row.id))).getSingleOrNull();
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
      imageBytes: preview?.image,
      imageMimeType: preview?.mimeType,
    );
  }

  Attachment _toAttachment(AttachmentRow row) => Attachment(
    id: row.id,
    blobId: row.blobId,
    fileName: row.fileName,
    kind: switch (row.kind) {
      'image' => AttachmentKind.image,
      'video' => AttachmentKind.video,
      'audio' => AttachmentKind.audio,
      _ => AttachmentKind.file,
    },
    sizeBytes: row.sizeBytes,
    mimeType: row.mimeType,
  );
}
