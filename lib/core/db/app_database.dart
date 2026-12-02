import 'package:drift/drift.dart';

import '../ids/ids.dart';
import '../time/hlc.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Chats,
    Items,
    Attachments,
    Blobs,
    BlobMeta,
    ItemTags,
    SpaceConfigs,
    RecoveryBundles,
    KeyEnvelopes,
    RelayCursors,
    DevicesCache,
    SyncDirty,
    AppSettingRows,
    LinkPreviews,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(blobMeta);
        await customStatement(
          'INSERT OR IGNORE INTO blob_meta '
          '(id, sha256, size_bytes, key, origin_device_id) '
          'SELECT id, sha256, size_bytes, key, origin_device_id FROM blobs',
        );
      }
      if (from < 3) {
        await m.addColumn(spaceConfigs, spaceConfigs.ownerSignPub);
        await m.createTable(recoveryBundles);
        await m.createTable(keyEnvelopes);
      }
      if (from < 4) {
        await m.createTable(appSettingRows);
        await m.createTable(linkPreviews);
      }
    },
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE VIRTUAL TABLE items_fts USING fts5('
        'item_id UNINDEXED, search_text, '
        "tokenize='unicode61 remove_diacritics 2')",
      );
      for (final statement in const [
        'CREATE INDEX idx_items_chat_created '
            'ON items (chat_id, created_at DESC)',
        'CREATE INDEX idx_attachments_item ON attachments (item_id)',
        'CREATE INDEX idx_item_tags_normalized '
            'ON item_tags (tag_normalized)',
        'CREATE INDEX idx_chats_name_normalized '
            'ON chats (name_normalized)',
        'CREATE INDEX idx_blobs_path ON blobs (path)',
        'CREATE INDEX idx_blobs_pinned ON blobs (pinned)',
        'CREATE INDEX idx_sync_dirty_type ON sync_dirty (entity_type)',
      ]) {
        await customStatement(statement);
      }
      await _seed();
    },
  );

  Future<void> _seed() async {
    final existing = await select(spaceConfigs).getSingleOrNull();
    if (existing != null) return;
    final ids = Ids();
    final spaceId = ids.newId();
    final now = DateTime.now().millisecondsSinceEpoch;
    final hlc = Hlc(now, 0, 'seed').text;
    await into(spaceConfigs).insert(
      SpaceConfigsCompanion.insert(
        // Drift treats a lone integer primary key as auto-incrementing, so the
        // companion field is a Value even though the column has no default.
        id: const Value(1),
        spaceId: spaceId,
        descriptorEpoch: const Value(0),
      ),
    );
    await into(chats).insert(
      ChatsCompanion.insert(
        id: ids.savedChatId(spaceId),
        name: 'Saved',
        nameNormalized: 'saved',
        isSaved: const Value(true),
        hlc: hlc,
        // Deterministic so devices sharing a space converge (createdAt is not
        // an LWW field).
        createdAt: 0,
        updatedAt: now,
      ),
    );
  }
}
