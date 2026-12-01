import 'package:drift/drift.dart';

import '../ids/ids.dart';
import '../time/hlc.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [
  Chats,
  Items,
  Attachments,
  Blobs,
  ItemTags,
  SpaceConfigs,
  RelayCursors,
  DevicesCache,
  SyncDirty,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement(
            'CREATE VIRTUAL TABLE items_fts USING fts5('
            'item_id UNINDEXED, search_text, '
            "tokenize='unicode61 remove_diacritics 2')",
          );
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
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
}
